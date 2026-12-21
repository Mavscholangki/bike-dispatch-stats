"""Original instrumental score and Foley, synchronized to the Remotion timeline."""
import json
from pathlib import Path
import subprocess
import numpy as np
import scipy.signal as sp
import pyloudnorm as pyln
import soundfile as sf
import imageio_ffmpeg

SR=48000
timeline=json.loads(Path('src/timeline.json').read_text())
N=round(timeline['seconds']*SR)
score=np.zeros((N,2),np.float32)
fx=np.zeros_like(score)
rng=np.random.default_rng(1304)
def add(track,start,signal,vol,pan=0):
    i=round(start*SR)
    length=min(len(signal),N-i)
    left,right=np.sqrt(np.array([1-pan,1+pan])*.5)*vol
    track[i:i+length,0]+=signal[:length]*left
    track[i:i+length,1]+=signal[:length]*right

def time(seconds):
    return np.arange(round(seconds*SR),dtype='f')/SR

def freq(note):
    return 440*2**((note-69)/12)

def rise(t,d):
    return 1-np.exp(-t/d)

def key(start,note,vol,pan=0,len_s=2.8,soft=False):
    t=time(len_s)
    f=freq(note)
    p=2*np.pi*f*t
    tau=.74 if not soft else 1.42
    env=rise(t,.006 if not soft else .082)*np.exp(-t/tau)*np.minimum(1,(len_s-t)/.25)
    # Short, woody attack and softly detuned damped tines.
    sound=(np.sin(p+.85*np.exp(-t/.06)*np.sin(2*p))+.44*np.sin(p*1.0026)
           +.23*np.sin(2.001*p)*np.exp(-t*3)+.085*np.sin(3.993*p)*np.exp(-t*8))
    x=env*sound
    add(score,start,x,vol,pan)
    if note>52:
        add(score,start+.314,x,.13*vol,-pan*.89)
        add(score,start+.63,x,.062*vol,pan*.55)

def bass(start,note,vol):
    t=time(1.88)
    p=freq(note)*2*np.pi*t
    add(score,start,(np.sin(p)+.13*np.sin(2*p))*rise(t,.028)*np.exp(-t*1.9)*np.minimum(1,(1.88-t)*10),vol)

def tap(at,gain,pan=0):
    t=time(.14)
    sample=sp.sosfilt(sp.butter(2,[2700,8200],fs=SR,btype='band',output='sos'),rng.normal(size=len(t)))
    add(score,at,sample*np.exp(-t*54)*rise(t,.002),gain,pan)

def ring(at,note,vol,pan=0,bike=False):
    t=time(2.1)
    p=2*np.pi*freq(note)*t
    sound=(np.sin(p)+.52*np.sin(p*1.004)+.23*np.sin(p*2.47)*np.exp(-t*3)
           +.14*np.sin(p*3.92)*np.exp(-t*5.4))
    if bike: sound+=.39*np.sin(1.61*p)*np.exp(-t*2.3)
    add(fx,at,sound*rise(t,.002)*np.exp(-t*2.42)*np.minimum(1,(2.1-t)/.08),vol,pan)

def air(at,seconds,vol):
    t=time(seconds)
    noise=rng.normal(size=len(t))
    airy=sp.sosfilt(sp.butter(3,[250,2350],btype='band',fs=SR,output='sos'),noise)
    swell=airy*np.sin(np.pi*t/seconds)**3
    add(fx,at,swell,.72*vol,-.45)
    add(fx,at+.042,swell,.56*vol,.46)

# Each bar is 2.5 s. Upper voices move by a small interval on each chord change.
chords=[
  (38,[54,57,61,64]), (33,[52,57,59,61]),
  (35,[54,57,59,62]), (31,[50,54,57,59]),
  (38,[52,54,57,62]), (42,[52,57,61,64]),
  (40,[52,55,59,62]), (33,[52,57,59,64]),
]
motifs=[[2,3,1,2],[0,1,3,2],[3,1,2,0],[1,0,2,1]]
for bar in range(102):
    start=bar*2.5
    group=bar//8
    theme=[0,0,0,2,2,0,4,4,2,6,4,0,0][group]
    idx=(bar+theme)%8
    root,ch=chords[idx]
    # Change density and register as the picture moves from the street into the app.
    calm=group in (0,3,5,8,9,10)
    vol=.67 if group in (8,9,10) else .96
    if bar%4==3: vol*=.83
    bass(start+.045,root,.34*vol)
    if not calm and bar%4!=3:bass(start+1.565,root+7,.108*vol)
    for j in (0,1,2,3):
        if j==2 and bar%2:continue
        key(start+.065+.03*j,ch[j],vol*(.078 if j else .107),pan=(j-1.5)*.27,len_s=4.45,soft=True)
    if bar%8 not in (3,7):
        melody=motifs[(bar+group)%4]
        for j,tick in enumerate([0,.945,1.24,1.875]):
            if calm and j in (1,3):continue
            if bar%4==1 and j==0:continue
            note=ch[melody[j]]+(12 if bar%8 in (0,1,4) else 0)
            key(start+.05+tick+rng.uniform(-.012,.012),note,vol*[.106,.052,.074,.061][j],.25*(-1)**(j+bar))
    if 17<start<252 and group not in (5,9):
        for j in (1,3,5,7):
            if calm and j not in (1,5):continue
            tap(start+.315*j+rng.uniform(-.008,.008),[.027,.042][(j//2)%2],.4*(-1)**(j//2))
        t=time(.38)
        for j in ([0] if calm else [0,1.25]):
            tone=np.sin(2*np.pi*(53*t+38*(1-np.exp(-t*47))/47))*rise(t,.006)*np.exp(-t*13)
            add(score,start+.012+j,tone,.16)

# Leave a rest before each reveal, then make one ascending statement.
for when,root,top in [(263.37,38,69),(267.19,35,71),(271.59,31,74)]:
    bass(when,root,.51)
    key(when,top,.24,-.2)
    key(when+.12,top-5,.148,.35)
    key(when+.315,top-12,.10,-.1)
    ring(when,top+12,.17,.26)
# Resolve the cadence when the street returns, then leave the bell to ring out.
for when,idx in [(274.03,3),(276.53,1),(279.03,0)]:
    root,ch=chords[idx]
    bass(when,root,.31)
    for i,n in enumerate(ch):
        key(when+i*.068,n,.102,.19*(i-1.5),len_s=4.5,soft=True)
    key(when+.34,ch[1]+12,.084,.38)
    if when < 279:
        key(when+1.51,ch[2]+12,.07,-.22)
key(279.52,74,.11,.06)
key(279.60,69,.10,-.3)
# Bicycle bells, passing wheels, selector clicks and graph accents.
for when,pan in [(.17,-.35),(5.85,.35),(16.53,-.23),(279.62,.35)]:
    ring(when,86,.135,pan,True)
    ring(when+.113,87,.058,pan+.08,True)
for when in [5.3,15.6,18.12,32.71,55.64,67.66,85.84,105.94,113.57,122.33,142,164.05,194.96,216,222.32,244,258.43,timeline["outroStart"]-.54]:
    air(when,1.19,.066 if when not in (5.3,15.6) else .112)
for when,note in [(37.78,74),(43.87,76),(48.5,81),(53.59,78),(78.65,78),(96.15,73),(108.58,78),(119.15,71),(138.91,76),(162.12,74),(227,71),(241.73,74),(255,69)]:
    ring(when,note,.094)
for when in [180.85,182.97,193.03,194.55,202.03,207.53,210.04,217.03]:
    t=time(.063)
    add(fx,when,np.sin(2*np.pi*(1210-4500*t)*t)*np.exp(-t*113),.145)
    add(fx,when,rng.normal(size=len(t))*np.exp(-t*120),.024)

meter=pyln.Meter(SR)
def gain(bus,target):
    bus*=10**((target-meter.integrated_loudness(bus))/20)

gain(score,-32.7)
gain(fx,-38.8)
mix=score+fx
mix[-SR:]*=np.linspace(1,0,SR)[:,None]
assert np.max(np.abs(mix))<.49
print('Bed',round(meter.integrated_loudness(mix),1),'LUFS, peak',round(np.max(np.abs(mix)),3))
sf.write('.work/score.wav',mix,SR,subtype='PCM_24')
subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(),'-loglevel','error','-y','-i','.work/score.wav',
                '-c:a','aac','-b:a','128k','-movflags','faststart','public/score.m4a'],check=True)
