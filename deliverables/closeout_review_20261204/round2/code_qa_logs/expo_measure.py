import sys, glob, os
import numpy as np
from PIL import Image
def meas(p):
    im = np.asarray(Image.open(p).convert('RGB')).astype(np.float32)/255.0
    h,w,_ = im.shape
    s = im[0:h:4, 0:w:4]
    l = 0.299*s[...,0]+0.587*s[...,1]+0.114*s[...,2]
    ys = np.arange(0,h,4)[:,None]; xs=np.arange(0,w,4)[None,:]
    x0=int(w*0.32); x1=int(w*0.68); y0=int(h*0.30); y1=int(h*0.78)
    roi = (xs>=x0)&(xs<=x1)&(ys>=y0)&(ys<=y1)
    roi_l = l[np.broadcast_to(roi,l.shape)]
    # linear-light mean for reference
    lin = np.where(s<=0.04045, s/12.92, ((s+0.055)/1.055)**2.4)
    ll = 0.2126*lin[...,0]+0.7152*lin[...,1]+0.0722*lin[...,2]
    return dict(w=w,h=h,mean=round(float(l.mean()),3), dark=round(float((l<0.04).mean()),3), roi_hi=round(float((roi_l>0.96).mean()*100),2), full_hi=round(float((l>0.96).mean()*100),2), lin_mean=round(float(ll.mean()),3))
for d in sys.argv[1:]:
    print('==', d)
    for p in sorted(glob.glob(os.path.join(d,'*.png'))):
        b=os.path.basename(p)
        if not (b.startswith('m6_') or b.startswith('ch1_') or b.startswith('gredo')): continue
        print(b, meas(p))
