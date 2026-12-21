"""Master the recorded sentence takes. Export caption timings used in the film and SRT."""
import io
import json
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import pyloudnorm as pyln
import scipy.signal as sp
import soundfile as sf

cues=json.loads(Path('src/cues.json').read_text())
clock=24000
timing=json.loads(Path('src/timeline.json').read_text())
seconds, fps=timing['seconds'], timing['fps']
frames=round(seconds*clock)
sound=np.zeros(frames,dtype=float)
meter=pyln.Meter(clock)
subs=[]
# Cue index, time in the take and matching phrase boundary.
cuts={
    6:(2.33,'每一列'),
    11:(1.37,'同样'),
    23:(2.36,'每 10'),
    31:(2.83,'这一小时'),
    33:(3.26,'平均每小时'),
    48:(1.92,'6 月'),
    49:(2.36,'这个小时'),
    51:(2.40,'建议备'),
    53:(3.63,'动态方案'),
    55:(1.83,'平均备车量'),
}
for i,cue in enumerate(cues):
    t,caption=cue[:2]
    next_t=cues[i+1][0] if i<len(cues)-1 else seconds
    path=Path('.work/takes')/f'{i:02}.wav'
    audio,rate=sf.read(path)
    assert rate==clock
    # Keep consonants intact. Limit change of tempo to the minimum needed for a breath.
    pause = .42 if next_t == timing["thanksAt"] else .24
    tempo=max(1,len(audio)/clock/(next_t-t-pause))
    assert tempo<1.17,(i,tempo)
    if tempo>1:
        out=subprocess.check_output([imageio_ffmpeg.get_ffmpeg_exe(),'-v','error','-i',str(path),
                '-af',f'atempo={tempo:.6f}','-ar',str(clock),'-f','wav','-acodec','pcm_f32le','-'])
        audio,sr=sf.read(io.BytesIO(out))
    audio=sp.sosfilt(sp.butter(2,75,btype='highpass',fs=rate,output='sos'),audio)
    LUFS=meter.integrated_loudness(audio)
    audio*=10**((-17.6-LUFS)/20)
    audio[:240]*=np.linspace(0,1,240)
    audio[-600:]*=np.linspace(1,0,600)
    # Soft knee only above -4.3 dBFS.
    hot=np.abs(audio)>.61
    audio[hot]=np.sign(audio[hot])*(.61+.16*np.tanh((np.abs(audio[hot])-.61)/.16))
    start=round(clock*t)
    end=start+len(audio)
    assert end/clock<next_t-.12, (i,end/clock,next_t)
    sound[start:end]=audio
    subend=min(next_t-.07,end/clock+.37)
    if next_t == timing["thanksAt"]:
        subend = min(subend,timing["outroStart"]+.77)
    if i in cuts:
        change,phrase=cuts[i]
        prefix,suffix=caption.split(phrase)
        assert .8<change<subend-t-.45
        subs.extend([[t,t+change,prefix.rstrip('，')],[t+change,subend,phrase+suffix]])
    else:
        subs.append([t,subend,caption])
    print(f'{i:02} {t:6.2f} {end/clock:6.2f} {tempo:.3f} {caption}')
sf.write('.work/mandarin.wav',sound,clock,subtype='PCM_24')
subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(),'-loglevel','error','-y','-i','.work/mandarin.wav',
                '-c:a','aac','-b:a','112k','-movflags','faststart','public/mandarin.m4a'],check=True)
for row in subs:
    row[0]=round(row[0]*fps)/fps
    row[1]=round(row[1]*fps)/fps
Path('src/subtitles.json').write_text(json.dumps(subs,ensure_ascii=False,indent=1)+'\n')
subprocess.run(['node', 'tools/subtitles.mjs'], check=True)
print('Mono speech',round(meter.integrated_loudness(sound),2),'LUFS')
