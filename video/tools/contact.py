"""Contact sheet from the rendered MP4 or a set of development stills."""
import argparse
from pathlib import Path
import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont
import subprocess
import math
import io

ap=argparse.ArgumentParser()
ap.add_argument('times',nargs='*',type=float)
ap.add_argument('-s','--stills',action='store_true')
ap.add_argument('-o','--out', default='out/keyframes.jpg')
ap.add_argument('-c','--cols',type=int,default=3)
ap.add_argument('-w','--width',type=int,default=640)
ap.add_argument('-i','--movie',default='out/bike-dispatch.mp4')
args=ap.parse_args()
t=args.times or [3.7,29.2,50.3,62.1,84.3,98.6,121.5,141.1,158,168.1,199.35,205.6,212.9,221,243.07,253.6,273,279.9]
w=args.width
h=int(w*9/16)
pad=14
fh=int(w/27)
rows=math.ceil(len(t)/args.cols)
grid=Image.new('RGB',((w+pad)*args.cols+pad, (h+2*fh+pad)*rows+pad),'#e3ebe7')
d=ImageDraw.Draw(grid)
font=ImageFont.truetype('Arial.ttf',fh) if Path('/System/Library/Fonts/Supplemental/Arial.ttf').exists() else ImageFont.load_default(size=fh)
for i,s in enumerate(t):
    if args.stills:
        img=Image.open(f'.work/stills/{s:g}.png')
    else:
        output=subprocess.check_output([imageio_ffmpeg.get_ffmpeg_exe(),'-loglevel','error','-ss',str(s),'-i',args.movie,'-frames:v','1','-f','image2pipe','-vcodec','png','-'])
        img=Image.open(io.BytesIO(output))
    x,y=pad+(w+pad)*(i%args.cols),pad+(h+2*fh+pad)*(i//args.cols)
    grid.paste(img.resize((w,h),Image.Resampling.LANCZOS),(x,y))
    d.text((x+4,y+h+fh*.42),f'{int(s//60):02d}:{s%60:04.1f}',font=font,fill='#284d53')
grid.save(args.out,quality=94,subsampling=0)
