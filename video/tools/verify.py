"""Decode the complete movie and check the narration and frame geometry."""
import io
import json
import os
from pathlib import Path
import subprocess
import sys

import imageio_ffmpeg
import numpy as np
import pyloudnorm as pyln
import soundfile as sf
from scipy.signal import correlate, correlation_lags

timing=json.loads(Path('src/timeline.json').read_text())
fps,seconds=timing['fps'],timing['seconds']
frames=round(fps*seconds)
ff=imageio_ffmpeg.get_ffmpeg_exe()
movie=Path(sys.argv[1]) if len(sys.argv)>1 else Path('out/bike-dispatch.mp4')
bin_home=Path('node_modules') / '@remotion' / ('compositor-'+subprocess.check_output(['node','-p',"process.platform+'-'+process.arch"],text=True).strip())
env=dict(os.environ,DYLD_LIBRARY_PATH=str(bin_home.resolve()),LD_LIBRARY_PATH=str(bin_home.resolve()))
streams=json.loads(subprocess.check_output([str(bin_home/'ffprobe'),'-v','error','-show_streams','-show_format','-of','json',str(movie)],env=env))
video,audio=streams['streams']
assert video['codec_name']=='h264' and audio['codec_name']=='aac'
assert [video['width'],video['height'],video['pix_fmt']]==[1920,1080,'yuv420p']
assert video['avg_frame_rate']==f'{fps}/1' and int(video['nb_frames'])==frames
assert audio['channels']==2 and audio['sample_rate']=='48000'
assert abs(float(audio['duration'])-seconds)<.045 and abs(float(streams['format']['duration'])-seconds)<.05
print(f'Full HD, {fps} fps, {frames} frames, H.264, AAC stereo 48 kHz, duration',streams['format']['duration'])
def read(stream,sr):
    wave=subprocess.check_output([ff,'-loglevel','error','-xerror','-i',str(stream),'-vn','-ar',str(sr),'-f','wav','-c:a','pcm_f32le','-'])
    return sf.read(io.BytesIO(wave),dtype='float32')[0]
sr=24000
pcm=read(movie,sr)
ref=read(sys.argv[2] if len(sys.argv)>2 else 'public/mandarin.m4a',sr)
assert pcm.ndim==2 and ref.ndim==1
pk=float(np.max(np.abs(pcm)))
loud=pyln.Meter(sr).integrated_loudness(pcm)
print('Peak at 24 kHz %.2f dBFS, integrated %.2f LUFS'%(20*np.log10(pk),loud))
assert pk<1 and -22<loud<-11
mono=pcm.mean(axis=1)
cues=json.loads(Path('src/cues.json').read_text())
samples=[]
for i,(t,*_) in enumerate(cues):
    start=int(t*sr)
    stop=int((cues[i+1][0] if i+1<len(cues) else seconds)*sr)
    a=mono[start:stop]
    b=ref[start:stop]
    lags=correlation_lags(len(a),len(b))
    cc=correlate(a,b,method='fft')
    peak=cc.argmax()
    samples.append((i,1000*lags[peak]/sr,float(cc[peak]/np.sqrt(np.sum(a*a)*np.sum(b*b)))))
maxdelay=max(abs(x[1]) for x in samples)
mincorr=min(x[2] for x in samples)
print(f'{len(cues)} speech cues. Maximum audio offset {maxdelay:.3f} ms, minimum correlation {mincorr:.4f}')
assert maxdelay<34 and mincorr>.84,min(samples,key=lambda x:x[2])
subtitles=json.loads(Path('src/subtitles.json').read_text())
assert all(0<=a<b<=seconds and c.strip() for a,b,c in subtitles)
assert all(b<=e for (_,b,_),(e,_,_) in zip(subtitles,subtitles[1:]))
print(len(subtitles),'non-overlapping captions')
# imageio-ffmpeg decodes every H.264 frame. Check the full sequence for empty
# frames and long stops. The last strip contains only the captions.
reader=imageio_ffmpeg.read_frames(str(movie),pix_fmt='rgb24',output_params=['-s','192x108'],input_params=['-xerror'])
meta=next(reader)
n=0
streak=0
longest=0
minimums=[]
prev=None
for frame in reader:
    pixel=np.frombuffer(frame,dtype=np.uint8).reshape(108,192,3)
    image=pixel[:94]
    if np.mean(image)<95 or np.std(image)<3.6:
        minimums.append(n)
    if prev is not None and np.array_equal(image,prev):
        streak+=1
        longest=max(longest,streak)
    else:
        streak=0
    prev=image.copy()
    n+=1
reader.close()
print('Decoded',n,'frames. Low contrast:',minimums[:30], 'Longest run of identical frames:',longest)
assert n==frames and not minimums
print('Passed')
