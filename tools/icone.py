import cv2, numpy as np, sys, json
from PIL import Image
SRC='/home/claude/src/All Cards/fronte/'
def blobs(nome, box):
    im=np.array(Image.open(SRC+nome+'.webp').convert('RGB'))
    H,W,_=im.shape
    x0,y0,x1,y1=[int(v) for v in (box[0]*W,box[1]*H,box[2]*W,box[3]*H)]
    roi=im[y0:y1,x0:x1].astype(np.int16)
    bg=np.median(roi.reshape(-1,3),axis=0)
    d=np.abs(roi-bg).sum(axis=2)
    hsv=cv2.cvtColor(roi.astype(np.uint8),cv2.COLOR_RGB2HSV)
    m=((d>90)&(hsv[:,:,1]>70)).astype(np.uint8)*255
    m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((7,7),np.uint8))
    n,lab,st,_=cv2.connectedComponentsWithStats(m)
    out=[]
    for i in range(1,n):
        x,y,w,h,a=st[i]
        if w>18 and h>18 and a>250:
            out.append((x+x0,y+y0,w,h))
    out.sort(key=lambda b:(b[1]//30,b[0]))
    return im,out
if __name__=='__main__':
    nome=sys.argv[1]; box=json.loads(sys.argv[2])
    im,b=blobs(nome,box)
    print(b)
