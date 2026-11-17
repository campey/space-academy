import numpy as np, json, sys
from PIL import Image
from scipy import ndimage as ndi

# Dev tool: cut the meerkit sprite sheet into transparent frames under art/meerkit/.
# Needs pillow, numpy and scipy.  Usage: python tools/slice_sprites.py <sheet.jpg> [out_dir]
# Rows are found by their y position: idle, move, action, jump, hit (top to bottom).
import sys
SRC=sys.argv[1]
OUT=sys.argv[2] if len(sys.argv) > 2 else 'art/meerkit'
im=Image.open(SRC).convert('RGB')
a=np.asarray(im).astype(np.float32)
H,W,_=a.shape
bg=np.array([63,83,109],dtype=np.float32)
d=np.abs(a-bg).sum(axis=2)
lab,n=ndi.label(d>60)
objs=ndi.find_objects(lab)
frames=[]
for i,sl in enumerate(objs,1):
    h=sl[0].stop-sl[0].start; w=sl[1].stop-sl[1].start
    area=int((lab[sl]==i).sum())
    if area>8000 and not (sl[0].start<330 and sl[1].start>=2380):
        frames.append(dict(i=i,y=sl[0].start,x=sl[1].start,h=h,w=w,sl=sl))
# rows by y
rows_def=[('idle',0,200),('move',300,400),('action',600,700),('jump',900,1000),('hit',1200,1300)]
CELL_W,CELL_H=300,284
report={}
for name,y0,y1 in rows_def:
    row=[f for f in frames if y0<=f['y']<y1]
    row.sort(key=lambda f:f['x'])
    top=min(f['y'] for f in row)
    report[name]=len(row)
    for k,f in enumerate(row):
        sl=f['sl']
        pad=6
        y_a=max(sl[0].start-pad,0); y_b=min(sl[0].stop+pad,H)
        x_a=max(sl[1].start-pad,0); x_b=min(sl[1].stop+pad,W)
        reg=a[y_a:y_b,x_a:x_b]
        # keep only this component (plus a 2px halo) so neighbours and boxes drop out
        comp=(lab[y_a:y_b,x_a:x_b]==f['i'])
        halo=ndi.binary_dilation(comp,iterations=2)
        dd=np.abs(reg-bg).sum(axis=2)
        alpha=np.clip((dd-30.0)/70.0,0,1)*halo
        # un-mix the background from soft edge pixels
        al=np.maximum(alpha,1e-3)[...,None]
        col=np.clip((reg-(1-al)*bg)/al,0,255)
        rgba=np.dstack([col,alpha*255]).astype(np.uint8)
        cell=Image.new('RGBA',(CELL_W,CELL_H),(0,0,0,0))
        cx=(sl[1].start+sl[1].stop)//2
        ox=CELL_W//2-(cx-x_a)
        oy=14+(y_a-top)
        cell.paste(Image.fromarray(rgba,'RGBA'),(ox,oy))
        cell.save(f'{OUT}/{name}_{k}.png',optimize=True)
print(report)
