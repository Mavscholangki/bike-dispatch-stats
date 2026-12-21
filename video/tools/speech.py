"""Generate individual Mandarin takes on Apple silicon with Qwen3 TTS."""
import argparse
import json
from pathlib import Path
from time import perf_counter

import mlx.core as mx
import numpy as np
import soundfile as sf
from mlx_audio.tts.utils import load_model

args = argparse.ArgumentParser()
args.add_argument('indices', type=int, nargs='*')
args.add_argument('--voice', default='serena')
args.add_argument('--dir', default='.work/takes')
args.add_argument('--seed', type=int, default=112)
args.add_argument('--temperature',type=float,default=0.53)
args.add_argument('--model', default='.work/voice')
args.add_argument('--style',default='用标准普通话讲述一部科普短片，声音自然清晰，语气轻松，带一点好奇，语速适中，数字要读准确。')
opts = args.parse_args()
directory = Path(opts.dir)
directory.mkdir(exist_ok=True,parents=True)
seconds = json.loads(Path('src/timeline.json').read_text())['seconds']
cues = json.loads(Path('src/cues.json').read_text())
print('Loading',opts.model,flush=True)
model=load_model(opts.model)
print(model.supported_speakers,flush=True)
for i in opts.indices or range(len(cues)):
    row=cues[i]
    text=row[-1]
    path=directory/f'{i:02}.wav'
    if not opts.indices and path.is_file():
        continue
    seed = {31: 394, 52: 394, 58: 42}.get(i, 112) if opts.seed == 112 else opts.seed
    mx.random.seed(seed+i)
    start=perf_counter()
    results = list(model.generate(text=text, voice=opts.voice, lang_code='chinese',
                   instruct=opts.style, temperature=opts.temperature, top_p=.88,top_k=34,
                   repetition_penalty=1.06,max_tokens=int((len(text)/3.1+3.5)*12.5)))
    signal=np.concatenate([np.array(result.audio).reshape(-1) for result in results])
    sr = results[0].sample_rate
    assert sr == 24000 and np.all(np.isfinite(signal)) and np.max(abs(signal)) > .005
    sf.write(path,signal,sr,subtype='FLOAT')
    goal=(cues[i+1][0] if i+1<len(cues) else seconds)-cues[i][0]
    print(f'{i:2d}  actual {len(signal)/sr:5.2f}  slot {goal:5.2f}  runtime {perf_counter()-start:4.1f}  {text}',flush=True)
    mx.clear_cache()
