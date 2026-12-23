# Recut Guard's rig: drop the smeared filler, close the outlines, add the bits that only show when he moves.
import json, io, os, zipfile, numpy as np, cv2, cairocffi as cairo, math
from PIL import Image
HERE=os.path.dirname(os.path.abspath(__file__)); S=HERE+'/../BlackTower/'; Z=zipfile.ZipFile(HERE+'/../../Riftwalker/Riftwalker-Motion.zip')
A=np.array(Image.open(S+'Atlas.png').convert('RGBA')); R=json.load(open(S+'motion.json'))['regions']
INK=(27,17,21)
def crop(n): x,y,w,h=R[n]; return A[y:y+h,x:x+w].copy()
def polymask(w,h,pts,k=.5):
    m=np.zeros((h*4,w*4),np.uint8); cv2.fillPoly(m,[np.round(np.array(pts)*k*4).astype(np.int32)],255); return cv2.resize(m,(w,h),interpolation=cv2.INTER_AREA)
def finish(im,mask,ink=1.9):
    a=np.minimum(im[...,3],mask); d=cv2.distanceTransform((cv2.copyMakeBorder(a,2,2,2,2,cv2.BORDER_CONSTANT,value=0)>110).astype(np.uint8),cv2.DIST_L2,5)[2:-2,2:-2]
    t=np.clip((ink+.7-d)/1.2,0,1)[...,None]; o=im.copy(); o[...,:3]=(im[...,:3]*(1-t)+np.array(INK)*t).astype(np.uint8); o[...,3]=a; return o
out={}
def cut(n,src,pts,ink=1.9,pre=None):
    im=crop(src)
    if pre: im=pre(im)
    out[n]=finish(im,polymask(im.shape[1],im.shape[0],pts),ink)
# --- skirt: rebuild the left folds that were hidden behind the arm
def skirt(im):
    h,w=im.shape[:2]; yy,xx=np.mgrid[0:h,0:w]
    bad=polymask(w,h,[(0,500),(128,500),(160,440),(160,510),(150,560),(118,566),(60,574),(0,600)])>0
    f=.78+.22*np.sin(xx*.33+yy*.06); wine=np.stack([116*f,50*f,63*f],-1)
    im[bad,:3]=wine[bad]; im[bad,3]=255
    bad2=polymask(w,h,[(0,360),(150,360),(150,410),(145,455),(165,488),(140,500),(100,500)])>0; im[bad2,3]=255; im[bad2,:3]=(wine*.72)[bad2]
    bad3=polymask(w,h,[(405,372),(470,372),(470,412),(430,412)])>0; im[bad3,3]=0
    return im
cut('Skirt','Chest',[(160,330),(395,330),(405,372),(425,400),(445,445),(470,540),(492,636),(380,660),(330,650),(275,662),(180,652),(90,640),(12,642),(24,612),(60,560),(112,500),(140,455),(130,405),(155,368)],pre=skirt)
def torso(im):
    h,w=im.shape[:2]; yy,xx=np.mgrid[0:h,0:w]
    # plain plate behind the shoulder and the arm
    bad=polymask(w,h,[(90,140),(195,136),(232,150),(214,190),(160,200),(150,300),(80,300)])>0; g=(.7+.3*np.clip((xx-60)/40,0,1)); c=np.stack([84*g,66*g,66*g],-1); im[bad,:3]=c[bad]; im[bad,3]=255
    bad=polymask(w,h,[(372,140),(392,160),(420,240),(420,300),(380,300),(384,205),(372,180)])>0; im[bad,:3]=(74,57,58); im[bad,3]=255
    return im
cut('Torso','Chest',[(205,30),(330,62),(392,20),(414,46),(400,88),(440,118),(470,170),(458,205),(430,206),(402,222),(404,300),(410,372),(330,372),(155,372),(160,300),(148,230),(176,150),(212,128)],pre=torso)
def boot(n,src,pts):
    cut(n,src,pts)
boot('LeftBoot','LeftBoot',[(118,116),(134,60),(170,54),(232,58),(304,70),(303,98),(288,144),(262,138),(246,200),(264,240),(264,324),(255,330),(105,330),(98,296),(112,250),(140,222),(136,200),(148,160),(138,122)])
boot('RightBoot','RightBoot',[(54,144),(66,64),(110,56),(160,58),(214,62),(220,108),(200,128),(196,196),(214,222),(276,276),(282,328),(60,328),(60,262),(82,226),(72,150)])
cut('CapeFold','Cape',[(70,150),(100,120),(150,110),(145,240),(166,268),(160,420),(95,416),(36,388),(48,342),(4,318),(40,190)])
cut('Mantle','Mantle',[(95,30),(180,4),(238,30),(200,78),(168,128),(143,196),(103,334),(2,291),(85,80)])
cut('Pauldron','Pauldron',[(122,55),(128,26),(160,12),(178,22),(328,140),(214,282),(145,240),(80,237),(25,300),(8,272),(38,240),(0,206),(4,195),(52,140),(58,98)])
cut('Cuff','Forearm',[(4,152),(66,82),(135,82),(150,118),(140,146),(112,166),(60,164)])
cut('Gauntlet','Gauntlet',[(12,10),(40,2),(115,0),(128,24),(144,78),(168,104),(168,160),(142,192),(85,194),(44,168),(48,138),(28,132),(34,96)])
cut('Grip','Grip',[(2,95),(48,58),(74,82),(74,28),(138,28),(142,72),(184,92),(178,190),(148,212),(148,264),(82,264),(78,228),(50,234),(8,200)])
def helm(im):
    h,w=im.shape[:2]; m=polymask(w,h,[(84,340),(158,352),(150,392),(84,384)])>0; im[...,:3]=cv2.inpaint(im[...,:3].copy(),m.astype(np.uint8)*255,4,cv2.INPAINT_TELEA); return im
cut('Helm','Helm',[(12,186),(75,146),(156,96),(164,72),(152,40),(172,10),(195,2),(226,16),(230,52),(216,66),(222,100),(290,124),(356,180),(352,375),(290,436),(24,338)],pre=helm)
out['Shield']=crop('Shield')
# drop stray specks around the shield
a=out['Shield'][...,3]; n,l,s,_=cv2.connectedComponentsWithStats((a>40).astype(np.uint8)); k=1+np.argmax(s[1:,4]); out['Shield'][...,3]=np.where(cv2.dilate((l==k).astype(np.uint8),np.ones((3,3)))>0,a,0)
out['Pennant']=crop('Pennant')
# --- drawn pieces
def canvas(w,h,fn):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,w,h); c=cairo.Context(s); fn(c); b=np.frombuffer(s.get_data(),np.uint8).reshape(h,s.get_stride()//4,4)[:,:w].copy(); al=b[...,3:4].astype(float); rgb=np.where(al>0,b[...,:3][...,::-1]*255./np.maximum(al,1),0); return np.dstack([np.clip(rgb,0,255).astype(np.uint8),b[...,3]])
rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
def limb(c):  # padded sleeve with two steel lames, used for upper arms and thighs
    c.new_path(); c.arc(32,32,27,math.pi,0); c.line_to(59,100); c.arc(32,100,27,0,math.pi); c.close_path(); rgb(c,(66,50,54)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
    g=cairo.LinearGradient(6,0,58,0); g.add_color_stop_rgb(0,.27,.2,.21); g.add_color_stop_rgb(.4,.47,.37,.36); g.add_color_stop_rgb(1,.24,.18,.19)
    for y in (34,62): c.rectangle(7.5,y,49,20); c.set_source(g); c.fill_preserve(); rgb(c,INK); c.set_line_width(2.4); c.stroke(); c.rectangle(9,y+15,46,3); rgb(c,(190,140,112)); c.fill()
out['Limb']=canvas(64,132,limb)
def cape(c):
    def shape(): c.new_path(); c.move_to(62,8); c.curve_to(110,0,190,0,226,10); c.curve_to(236,90,244,180,250,262); c.curve_to(222,286,206,270,186,280); c.curve_to(160,296,142,276,118,288); c.curve_to(92,300,66,284,16,268); c.curve_to(26,180,40,90,62,8); c.close_path()
    shape(); g=cairo.LinearGradient(0,0,0,290); g.add_color_stop_rgb(0,.17,.09,.115); g.add_color_stop_rgb(1,.36,.16,.205); c.set_source(g); c.fill()
    c.save(); shape(); c.clip()
    for x0,x1,w in ((92,72,12),(128,120,16),(164,170,12),(200,222,14)):
        c.move_to(x0,0); c.line_to(x1-w,300); c.line_to(x1+w,300); c.close_path(); rgb(c,(46,22,30),.75); c.fill()
        c.move_to(x0+7,30); c.line_to(x1+w+9,300); rgb(c,(140,62,78),.5); c.set_line_width(2.4); c.stroke()
    c.restore(); shape(); rgb(c,INK); c.set_line_width(4.4); c.stroke()
out['Cape']=canvas(266,300,cape)
def neck(c):
    c.save(); c.translate(70,38); c.scale(66,34); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(50,38,42)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.4); c.stroke()
    c.save(); c.translate(70,44); c.scale(62,27); c.arc(0,0,1,.05*math.pi,.95*math.pi); c.restore(); rgb(c,(150,112,98)); c.set_line_width(4); c.stroke()
out['Neck']=canvas(140,76,neck)
# --- effect sprites (white ones are tinted when drawn)
sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA'))
P,B,H=sh('Puffs'),sh('Bits'),sh('HaloB')
def grab(s,x,y,w,h,to=None):
    i=s[y:y+h,x:x+w].copy(); 
    if to: 
        f=i.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,to,interpolation=cv2.INTER_AREA); f[...,:3]=np.where(f[...,3:4]>0,f[...,:3]*255/np.maximum(f[...,3:4],1),0); i=np.clip(f,0,255).astype(np.uint8)
    return i
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): 
    q=grab(P,x,y,128,128,(84,84)); q[...,:3]=np.clip(q[...,:3].astype(int)+18,0,255); out['fxDust%d'%i]=q
out['fxStar']=grab(H,680,800,200,200,(96,96)); out['fxGlow']=grab(P,724,0,160,160,(72,72)); out['fxRing']=grab(P,260,0,256,256,(170,170)); out['fxBurst']=grab(P,0,0,256,256,(140,140)); out['fxStreak']=grab(B,304,972,256,32,(160,20))
def chip(pts,lite):
    def f(c):
        c.move_to(*pts[0]); [c.line_to(*p) for p in pts[1:]]; c.close_path(); rgb(c,(150,112,92)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3); c.set_line_join(cairo.LINE_JOIN_ROUND); c.stroke()
        c.move_to(*lite[0]); [c.line_to(*p) for p in lite[1:]]; c.close_path(); rgb(c,(226,184,150)); c.fill()
    return canvas(36,36,f)
out['fxChip0']=chip([(5,12),(18,4),(31,12),(27,29),(9,30)],[(9,13),(18,7),(27,13),(16,18)])
out['fxChip1']=chip([(6,18),(16,5),(31,18),(20,31)],[(10,17),(16,9),(24,17),(15,20)])
out['fxChip2']=chip([(4,10),(28,6),(32,22),(12,29)],[(8,12),(26,9),(27,14),(11,18)])
def sweep(c):  # the plain steel swipe of the shield edge
    c.move_to(20,6); c.curve_to(120,18,132,190,20,214); c.curve_to(92,170,92,60,20,6); c.close_path(); c.set_source_rgba(1,1,1,1); c.fill()
out['fxSweep']=canvas(120,220,sweep)
def crack(c):
    import random; r=random.Random(5)
    for i in range(11):
        a=2*math.pi*(i+r.random()*.6)/11; L=.55+.45*r.random(); x=110+math.cos(a)*104*L; y=30+math.sin(a)*27*L; mx=110+math.cos(a+.18)*52*L; my=30+math.sin(a+.18)*13*L
        c.move_to(110+math.cos(a+1.5)*7,30+math.sin(a+1.5)*3); c.line_to(mx,my-1.5); c.line_to(x,y); c.line_to(mx,my+2.5); c.line_to(110-math.cos(a+1.5)*7,30-math.sin(a+1.5)*3); c.close_path()
    rgb(c,(26,15,22)); c.fill_preserve(); rgb(c,(120,84,78),.8); c.set_line_width(1); c.stroke()
out['fxCrack']=canvas(220,60,crack)
# the tower off his own shield, on its own
im=crop('Shield'); w,h=im.shape[1],im.shape[0]
t=[(61,111),(79,111),(80,124),(92,122),(92,109),(107,109),(108,122),(121,122),(121,109),(136,110),(137,123),(145,123),(145,112),(161,113),(161,152),(150,170),(155,310),(162,312),(162,335),(61,335),(61,313),(70,311),(76,172),(62,152)]
mk=polymask(w,h,[(x-0,y) for x,y in t],1); tw=finish(im,mk,1.4)[106:338,57:166]; 
arch=polymask(109,232,[(48,226),(48,192),(55,181),(63,177),(71,182),(75,192),(75,226)],1)>0
out['fxTower']=tw
def mono(i): # brighter, warmer copy used for the ward
    o=i.astype(np.float32); l=o[...,:3].mean(-1,keepdims=True); o[...,:3]=np.clip(l*np.array([1.5,1.22,.82])+np.array([26,14,0]),0,255); return o.astype(np.uint8)
out['fxWard']=mono(tw)
# --- pack into one 1024 sheet
import rectpack
pk=rectpack.newPacker(rotation=False); names=list(out)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); reg={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; reg[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
Image.fromarray(sheet).save(HERE+'/Sheet.png'); json.dump(reg,open(HERE+'/regions.json','w'))
print(len(reg))
