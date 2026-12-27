import numpy as np, cv2, os
from PIL import Image
SRC='/home/claude/src/All Cards/fronte/'
OUT='/home/claude/icone/'
L={
 'moneta':('Gold Pan',(244,576,94,90)),'bussola':('Automobile',(244,573,95,95)),'tavoletta':('Carrier Pigeon',(259,572,78,99)),
 'gioiello':('Trowel',(343,576,95,92)),'freccia':('Pickaxe',(406,570,63,104)),'lampo':('Gold Pan',(184,586,47,77)),
 'pesca':('Pack Donkey',(232,568,77,109)),'esilia':('Axe',(223,568,78,108)),'brucia':('Rope',(167,568,76,108)),
 'triangolo':('Rope',(254,586,32,69)),'paura':('Serpents Gold',(63,585,76,107)),'ricarica':('Coffee',(324,569,86,108)),
 'migliora':('Traders Scales',(104,569,105,107)),'sconfiggi':('War Club',(254,581,122,90)),'guardiano':('Bow and Arrows',(361,525,79,62)),
 'archeologo':('Ostrich',(80,634,68,69)),'campo':('Lantern',(365,602,38,35)),'liv1':('Binoculars',(377,601,26,39)),
 'liv2':('Tent',(197,588,47,39)),'idolo':('Brush',(356,557,58,67)),'quaderno':('Journal',(206,614,58,75)),
 'assistente':('Decorated Horn',(77,554,54,78)),
 'barca':('Rope',(33,30,90,90)),'auto':('Ostrich',(33,30,90,90)),'aereo':('Hot Air Balloon',(33,30,90,90)),'stivale':('Goat',(33,30,90,90)),
 'oggetto':('Rope',(500,25,112,112)),'artefatto':('Serpents Gold',(500,25,112,112)),
}
os.makedirs(OUT,exist_ok=True)
fogli=[]
for n,(c,(x,y,w,h)) in L.items():
    im=np.array(Image.open(SRC+c+'.webp').convert('RGB'))
    p=6
    roi=im[max(0,y-p):y+h+p, max(0,x-p):x+w+p]
    if n in('barca','auto','aereo','stivale','oggetto','artefatto'):
        a=np.full(roi.shape[:2],255,np.uint8)
    else:
        # sfondo pergamena: campiona attorno all'icona
        ring=np.concatenate([roi[:3].reshape(-1,3),roi[-3:].reshape(-1,3),roi[:,:3].reshape(-1,3),roi[:,-3:].reshape(-1,3)])
        bg=np.median(ring,axis=0)
        d=np.abs(roi.astype(int)-bg).sum(axis=2)
        a=np.clip((d-25)*6,0,255).astype(np.uint8)
        a=cv2.GaussianBlur(a,(3,3),0)
    rgba=np.dstack([roi,a])
    Image.fromarray(rgba,'RGBA').save(OUT+n+'.png')
    fogli.append((n,Image.fromarray(rgba,'RGBA')))
S=Image.new('RGBA',(130*8,140*((len(fogli)+7)//8)),(233,216,176,255))
from PIL import ImageDraw
d=ImageDraw.Draw(S)
for i,(n,im) in enumerate(fogli):
    im.thumbnail((100,100)); S.alpha_composite(im,((i%8)*130+10,(i//8)*140+5)); d.text(((i%8)*130+10,(i//8)*140+118),n,fill='black')
S.convert('RGB').save('/home/claude/sheets/icone.jpg')
