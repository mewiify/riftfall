# Recut the Bubble Tea brewer from the full-size portrait: cauldron lid, glass globe and faces, boiler, robe, sleeves and boots.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/Brewer.png').convert('RGBA')); F=.74
INK=(24,14,22); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
SKIN,PLUM,DARK,GOLD,PINK,GLASS,HAIR=(176,112,92),(92,40,72),(62,28,54),(206,142,84),(232,190,186),(168,108,176),(196,128,190)
out={}; box={}
def pm(shape,pts,off=(0,0)):
    m=np.zeros((shape[0]*2,shape[1]*2),np.uint8); cv2.fillPoly(m,[np.round((np.array(pts)-np.array(off))*2).astype(np.int32)],255); return cv2.resize(m,(shape[1],shape[0]),interpolation=cv2.INTER_AREA)
def finish(im,mask,ink=3.6):
    a=np.minimum(im[...,3],mask); d=cv2.distanceTransform((cv2.copyMakeBorder(a,2,2,2,2,cv2.BORDER_CONSTANT,value=0)>110).astype(np.uint8),cv2.DIST_L2,5)[2:-2,2:-2]
    t=np.clip((ink+.8-d)/1.6,0,1)[...,None]; o=im.copy(); o[...,:3]=(im[...,:3]*(1-t)+np.array(INK)*t).astype(np.uint8); o[...,3]=a
    n,l,s,_=cv2.connectedComponentsWithStats((a>60).astype(np.uint8)) # drop loose specks
    for k in range(1,n):
        if s[k,4]<400: o[...,3][cv2.dilate((l==k).astype(np.uint8),np.ones((3,3)))>0]=0
    return o
def small(im,to=None):
    f=im.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,to or (max(1,round(im.shape[1]*F)),max(1,round(im.shape[0]*F))),interpolation=cv2.INTER_AREA); f[...,:3]=np.where(f[...,3:4]>.5,f[...,:3]*255/np.maximum(f[...,3:4],.5),0); return np.clip(f,0,255).astype(np.uint8)
def cut(n,pts,src=None,ink=3.6):
    src=M if src is None else src; p=np.array(pts); x0,y0=np.maximum(p.min(0)-3,0); x1,y1=p.max(0)+3; im=src[y0:y1,x0:x1].copy(); im=finish(im,pm(im.shape,pts,(x0,y0)),ink)
    ys,xs=np.where(im[...,3]>8); im=im[ys.min():ys.max()+1,xs.min():xs.max()+1]; x0+=xs.min(); y0+=ys.min()
    out[n]=small(im); box[n]=[float(x0+im.shape[1]/2),float(y0+im.shape[0]/2),im.shape[1],im.shape[0]]
def canvas(w,h,fn):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,w,h); c=cairo.Context(s); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); fn(c); b=np.frombuffer(s.get_data(),np.uint8).reshape(h,s.get_stride()//4,4)[:,:w].copy(); al=b[...,3:4].astype(float); q=np.where(al>0,b[...,:3][...,::-1]*255./np.maximum(al,1),0); return np.dstack([np.clip(q,0,255).astype(np.uint8),b[...,3]])
def poly(c,pts,col,ink=0,a=1):
    c.move_to(*pts[0]); [c.line_to(*q) for q in pts[1:]]; c.close_path(); rgb(c,col,a)
    if ink: c.fill_preserve(); rgb(c,INK); c.set_line_width(ink); c.stroke()
    else: c.fill()
def line(c,w,pts,col=INK): c.move_to(*pts[0]); (c.curve_to(*pts[1],*pts[2],*pts[3]) if len(pts)==4 else [c.line_to(*q) for q in pts[1:]]); rgb(c,col); c.set_line_width(w); c.stroke()

S0=M.shape[:2]; dil=lambda m,k:cv2.dilate(m,np.ones((k,k),np.uint8)); grown=lambda pts,k:dil(pm(S0,pts),k)>0
def under(paint,hide,src=None): # the painting on top of what we paint behind the things in front
    s=M if src is None else src; p=canvas(1440,1440,paint); a=(s[...,3:4]/255.)*(~hide)[...,None]; pa=p[...,3:4]/255.; al=a+pa*(1-a); return np.dstack([(s[...,:3]*a+p[...,:3]*pa*(1-a))/np.maximum(al,1e-4),al*255]).clip(0,255).astype(np.uint8)

LID=[(545,302),(538,290),(544,277),(575,269),(604,255),(602,226),(620,208),(646,208),(668,222),(674,231),(700,221),(700,198),(660,188),(646,155),(658,124),(698,102),(740,99),(786,108),(814,140),(812,166),(792,190),(770,199),(768,214),(802,221),(846,239),(882,260),(912,271),(918,284),(906,301),(840,317),(770,327),(705,337),(650,340),(590,334),(556,319)]
FAR=[(845,582),(848,566),(870,561),(906,578),(918,604),(927,623),(946,624),(958,644),(986,648),(990,690),(1020,734),(1021,766),(1010,806),(990,817),(950,812),(920,802),(900,782),(892,756),(880,742),(872,706),(870,690),(878,660),(889,654),(878,638),(858,612)]
ARM=[(664,706),(690,680),(722,674),(742,690),(752,712),(748,764),(735,812),(722,870),(726,897),(709,970),(701,1007),(690,1010),(622,990),(542,952),(517,926),(529,896),(537,886),(568,834),(600,800),(630,770),(637,745)]
HAND=[(536,988),(544,974),(562,960),(580,950),(640,975),(636,1026),(618,1024),(600,1006),(586,1026),(560,1031),(543,1026),(540,1006)]
TORSO=[(592,628),(598,617),(690,600),(738,590),(784,586),(796,612),(815,602),(836,606),(846,590),(872,588),(905,640),(930,700),(925,770),(900,806),(740,818),(733,800),(742,740),(700,690),(692,668),(712,648),(650,646)]
BOIL=[(374,732),(388,714),(402,714),(418,690),(432,678),(430,642),(440,604),(470,584),(500,581),(530,589),(552,604),(560,630),(587,634),(587,656),(613,664),(616,690),(632,660),(634,640),(660,630),(686,642),(692,664),(680,720),(690,800),(680,960),(642,986),(560,997),(490,997),(474,975),(484,957),(460,970),(430,957),(406,914),(416,868),(394,850),(386,836),(374,828),(378,808),(391,800),(393,746)]
RIB=[(545,1024),(574,1024),(566,1062),(537,1232),(476,1186)]
cut('Lid',LID)
cut('FarArm',FAR)
cut('Sleeve',ARM)
cut('Hand',HAND,under(lambda c:poly(c,[(560,950),(640,950),(640,1000),(560,1000)],(74,44,60)),grown(ARM,5)))
def tor(c): poly(c,[(690,640),(940,640),(930,810),(730,820)],PLUM); poly(c,[(740,775),(930,762),(925,800),(738,816)],(84,56,50)); poly(c,[(700,660),(740,660),(745,740),(700,700)],(104,48,80))
cut('Torso',TORSO,under(tor,grown(FAR,7)|grown(ARM,3)))
def boiler(c):
    c.save(); c.translate(565,820); c.scale(122,132); c.arc(0,0,1,0,2*math.pi); c.restore(); g=cairo.LinearGradient(565,690,565,950); g.add_color_stop_rgb(0,.60,.33,.62); g.add_color_stop_rgb(.42,.55,.29,.60); g.add_color_stop_rgb(.46,.62,.34,.68); g.add_color_stop_rgb(1,.42,.20,.50); c.set_source(g); c.fill_preserve(); rgb(c,INK); c.set_line_width(5); c.stroke(); [(c.arc(x,y,q,0,7),rgb(c,(206,136,218)),c.fill_preserve(),rgb(c,(110,52,128)),c.set_line_width(2.4),c.stroke()) for x,y,q in ((622,842,13),(652,806,8),(600,884,9),(640,880,6))]; poly(c,[(530,925),(640,930),(640,990),(530,990)],(168,108,66))
cut('Boiler',BOIL,under(boiler,grown(ARM,7)|grown(HAND,7)|grown(TORSO,5)|grown([(480,985),(560,985),(520,1050),(470,1050)],3)))
cut('Ribbon',RIB,under(lambda c:poly(c,[(548,990),(580,990),(574,1050),(545,1050)],(126,150,116)),grown(HAND,5)))
SK=[(733,794),(925,788),(967,850),(986,864),(1020,918),(1000,940),(1002,960),(1063,1126),(1030,1166),(953,1223),(941,1180),(905,1192),(888,1150),(873,1137),(784,1096),(766,1180),(757,1223),(700,1211),(590,1161),(576,1186),(545,1181),(538,1160),(438,1104),(500,1000),(530,960),(610,880),(700,826)]
def robe(c): poly(c,[(500,960),(740,800),(930,790),(930,900),(760,1040),(560,1100),(440,1104)],PLUM); poly(c,[(470,1110),(510,1000),(590,990),(560,1150)],(84,34,66)); poly(c,[(730,790),(930,780),(930,815),(730,830)],(84,56,50))
cut('Skirt',SK,under(robe,grown(ARM,9)|grown(HAND,9)|grown(RIB,7)|grown(BOIL,3)|grown(FAR,7)|grown([(500,960),(745,780),(742,930),(705,1022),(560,1042),(530,1000)],3)))
def boot(c): poly(c,[(592,1080),(684,1080),(684,1200),(592,1200)],(70,36,58)); poly(c,[(802,1080),(902,1080),(902,1200),(802,1200)],(70,36,58))
cut('BootN',[(596,1100),(682,1100),(690,1195),(688,1236),(674,1242),(677,1266),(686,1300),(690,1303),(688,1334),(630,1339),(560,1333),(556,1302),(565,1298),(569,1260),(588,1226),(580,1212),(584,1190)],under(boot,grown([(540,1100),(600,1160),(760,1222),(770,1100)],5)))
cut('BootF',[(806,1100),(900,1100),(910,1172),(910,1221),(902,1226),(914,1250),(942,1264),(957,1294),(965,1299),(962,1327),(905,1332),(870,1326),(855,1316),(840,1327),(790,1323),(786,1297),(795,1290),(797,1226),(790,1220),(795,1182)],under(boot,grown([(780,1090),(873,1138),(900,1120),(895,1100)],5)))
# --- the globe, whole: more hair and glass where the lid and the collar were
def globe(c):
    c.save(); c.translate(728,452); c.scale(246,176); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,GLASS); c.fill_preserve(); rgb(c,(238,200,240)); c.set_line_width(14); c.stroke_preserve(); rgb(c,INK); c.set_line_width(5); c.stroke()
    c.save(); c.translate(735,370); c.scale(150,74); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,HAIR); c.fill(); poly(c,[(660,560),(860,560),(840,620),(690,622)],(150,90,80)); [line(c,3.4,[(735+x*.3,300),(735+x,350)],(130,74,126)) for x in (-90,-40,20,70)]
    c.save(); c.translate(735,296); c.scale(118,17); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(70,34,70)); c.fill_preserve(); rgb(c,(206,142,84)); c.set_line_width(7); c.stroke_preserve(); rgb(c,INK); c.set_line_width(2); c.stroke()
GL=[(round(728+249*math.cos(a/24*math.pi)),round(452+180*math.sin(a/24*math.pi))) for a in range(48)]
cut('Globe',GL,under(globe,grown(LID,5)|grown(TORSO,7)|grown(FAR,7)|grown(BOIL,5)))
# --- faces: paint the eyes and mouth out, then draw new ones over the same skin
X0,Y0,X1,Y1=704,446,912,574; near=[(712,502),(720,491),(770,477),(798,472),(804,482),(796,516),(772,530),(735,524)]; far=[(840,467),(870,457),(890,451),(901,457),(892,490),(870,501),(844,498)]; mouth=[(820,552),(834,532),(850,530),(851,552),(838,568),(823,567)]
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def face(n,fn,areas=(near,far,mouth)):
    im=M[Y0:Y1,X0:X1].copy(); mk=np.zeros(im.shape[:2],np.uint8)
    for a in areas: cv2.fillPoly(mk,[np.array(a)-np.array([X0,Y0])],255)
    im[...,:3]=np.median(M[482:500,812:832,:3].reshape(-1,3),0); im[...,3]=cv2.GaussianBlur(mk,(5,5),0); o=over_(im,canvas(X1-X0,Y1-Y0,lambda c:(c.translate(-X0,-Y0),fn(c)))); out[n]=small(o); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
def lids(c): line(c,7.5,[(724,498),(744,518),(778,518),(798,496)]); line(c,6.5,[(846,478),(858,494),(880,490),(892,470)]); [line(c,3.4,q) for q in ([(730,508),(722,516)],[(742,515),(737,525)],[(888,480),(896,485)])]
def asleep(c): lids(c); line(c,4.5,[(830,552),(836,556),(842,554),(846,549)])
def yawn(c): lids(c); c.save(); c.translate(838,547); c.scale(16,22); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(96,28,40)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); c.save(); c.translate(836,558); c.scale(10,8); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(222,120,120)); c.fill()
def eye(c,x,y,w,h):
    c.save(); c.translate(x,y); c.scale(w,h); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(250,240,232)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.6); c.stroke(); c.save(); c.translate(x+3,y+1); c.scale(w*.66,h*.74); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(236,160,48)); c.fill_preserve(); rgb(c,(110,60,30)); c.set_line_width(3); c.stroke(); c.arc(x+4,y+2,w*.26,0,7); rgb(c,(70,36,30)); c.fill(); c.arc(x-2,y-h*.36,w*.2,0,7); rgb(c,(255,255,255)); c.fill()
def awake(c): eye(c,764,500,29,27); eye(c,870,478,19,24); line(c,7,[(728,488),(746,470),(780,466),(800,484)]); line(c,6,[(848,464),(858,452),(882,450),(894,464)]); c.save(); c.translate(838,549); c.scale(8,10); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(96,28,40)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
def smile(c): line(c,7.5,[(726,514),(742,484),(782,482),(800,506)]); line(c,6.5,[(846,494),(856,466),(882,464),(892,484)]); c.move_to(820,544); c.curve_to(832,548,844,546,852,538); c.curve_to(852,562,826,568,820,544); c.close_path(); rgb(c,(96,28,40)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
def hurt(c): line(c,7.5,[(728,480),(792,504),(732,522)]); line(c,6.5,[(894,460),(852,482),(892,498)]); c.move_to(822,552); c.curve_to(832,540,844,538,852,546); c.curve_to(846,558,834,562,822,552); c.close_path(); rgb(c,(250,240,232)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
face('FaceSleep',asleep); face('FaceYawn',yawn); face('FaceAwake',awake); face('FaceSmile',smile); face('FaceHurt',hurt)
# --- drawn pieces
def leg(c): c.new_path(); c.arc(42,42,37,math.pi,0); c.line_to(79,170); c.line_to(5,170); c.close_path(); rgb(c,(76,40,62)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.6); c.stroke(); poly(c,[(9,50),(28,40),(30,166),(9,166)],(56,28,48))
out['Leg']=small(canvas(84,174,leg))
def neck(c): c.rectangle(4,4,152,74); rgb(c,(70,36,60)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke()
out['Neck']=small(canvas(160,82,neck))
# --- effects (white ones are tinted when drawn)
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+24,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(140,140)); out['fxBurst']=g(P,0,0,256,256,(120,120)); out['fxStreak']=g(BT,304,972,256,32,(130,16))


# Potions and bubbles are taken from the painting itself, so they match: glass from the globe, vials off the belt, the boiler as a flask.
def ell(shape,cx,cy,rx,ry,soft=1.2): yy,xx=np.mgrid[0:shape[0],0:shape[1]]; r=np.hypot((xx-cx)/rx,(yy-cy)/ry); return np.clip((1-r)*min(rx,ry)/soft+.5,0,1)
def comp(a,b,m=None): # b over a, both rgba
    if m is not None: b=b.copy(); b[...,3]=(b[...,3]*m).astype(np.uint8)
    return over_(a,b)
G=M[446:466,:,:3].astype(np.float32).mean(0) # one line of the globe's glass, rim to middle, at eye height
prof=np.stack([G[485+k] for k in range(66)]); mid=np.array([186,120,184],np.float32); w_=np.clip((np.arange(66)-14)/22,0,1)[:,None]; w_=w_*w_*(3-2*w_); prof=prof*(1-w_)+mid*w_
SHINE=M[340:400,540:608].copy(); SHINE[...,3]=(SHINE[...,3]*ell(SHINE.shape,34,30,31,27,5)*np.clip((SHINE[...,:3].min(-1).astype(float)-150)/50,0,1)).astype(np.uint8)
def glass(R,clear=.3,rim=None): # a ball of her globe's glass
    n=2*R+4; yy,xx=np.mgrid[0:n,0:n].astype(np.float32); dx,dy=xx-R-1.5,yy-R-1.5; r=np.hypot(dx,dy); k=np.clip((R-r)/R*(150 if rim is None else rim),0,65.9); k0=k.astype(int); f=(k-k0)[...,None]; c=prof[k0]*(1-f)+prof[np.minimum(k0+1,65)]*f
    lit=np.clip((-dx*.55-dy*.83)/R,-1,1); c=c*(1+.16*np.where(lit>.25,1,np.where(lit<-.35,-1,0))[...,None]*np.clip(r/R*1.6-.6,0,1)[...,None]) # two soft cel steps, like the globe
    pool=np.clip((dy/R-.34+.05*np.sin(dx/R*7))*18,0,1)[...,None]*np.clip(1-r/R,0,1)[...,None]**.3; c=c*(1-pool*.55)+np.array([206,124,206])*pool*.55
    d=R-r; ink=np.clip((max(2.2,R*.02)-d)/1.4+.5,0,1)[...,None]; c=c*(1-ink)+np.array(INK)*ink
    a=np.clip(d+.5,0,1)*(clear+(1-clear)*np.clip((r/R-.55)/.4,0,1)**1.4); a=np.maximum(a,np.clip(d+.5,0,1)*ink[...,0]); a=np.maximum(a,np.clip(d+.5,0,1)*pool[...,0]*.7)
    o=np.dstack([np.clip(c,0,255),a*255]).astype(np.uint8)
    for (u,v,q) in ((-.40,-.46,.62),(-.62,-.06,.17),(.46,.50,.20)):
        h=max(5,int(R*q)); sh=cv2.resize(SHINE,(h,int(h*.86)),interpolation=cv2.INTER_AREA if h<68 else cv2.INTER_CUBIC); x=int(R+u*R-h/2); y=int(R+v*R-h*.43); y2,x2=min(n,y+sh.shape[0]),min(n,x+sh.shape[1]); o[y:y2,x:x2]=over_(o[y:y2,x:x2],sh[:y2-y,:x2-x])
    return o
def ball(cx,cy,r): im=M[cy-r-2:cy+r+3,cx-r-2:cx+r+3].copy(); im[...,3]=(255*ell(im.shape,r+2,r+2,r,r)).astype(np.uint8); return im
big=glass(150); PB=ball(530,458,20) # one of the bubbles painted inside the globe
for (u,v,q) in ((-.55,.42,1.),(.62,-.18,.8),(-.2,.72,.7),(.30,.66,.55)): z=int(41*q); b=cv2.resize(PB,(z,z),interpolation=cv2.INTER_AREA); x=int(152+u*150-z/2); y=int(152+v*150-z/2); big[y:y+z,x:x+z]=over_(big[y:y+z,x:x+z],b)
out['fxBubble']=small(big,(230,230))
bead=cv2.resize(glass(60,.42,110),(56,56),interpolation=cv2.INTER_AREA); out['fxBead']=bead
# the vials: the left one off the belt, once as it is and once with her brew in it
def potion(pts,box_,lilac):
    x0,y0,x1,y1=box_; im=cv2.resize(M[y0:y1,x0:x1],None,fx=2.5,fy=2.5,interpolation=cv2.INTER_CUBIC); m=cv2.GaussianBlur(pm(im.shape,[((x-x0)*2.5,(y-y0)*2.5) for x,y in pts]),(13,13),0); m=np.clip((m.astype(int)-100)*5,0,255).astype(np.uint8); im=finish(im,m,5)
    if lilac: h=cv2.cvtColor(im[...,:3],cv2.COLOR_RGB2HSV).astype(np.int32); g_=((h[...,0]>38)&(h[...,0]<95)&(h[...,1]>18)); h[...,0]=np.where(g_,148,h[...,0]); h[...,1]=np.where(g_,np.clip(h[...,1]*1.7,0,190),h[...,1]); im[...,:3]=cv2.cvtColor(np.clip(h,0,255).astype(np.uint8),cv2.COLOR_HSV2RGB)
    return small(im,(im.shape[1]//2,im.shape[0]//2))
VIAL=[(757,838),(764,832),(792,836),(794,852),(787,861),(790,874),(782,908),(774,920),(760,922),(746,914),(740,904),(748,868),(757,856)]
out['fxVial']=potion(VIAL,(736,826,800,928),False)
# the flask: her boiler without the pipes, with the hidden glass filled in
ox,oy=555-140,805-198; W=np.zeros((330,280,4),np.uint8); yy,xx=np.mgrid[0:330,0:280].astype(np.float32); R_=118.; cx,cy=139.5,197.; rr=np.hypot(xx-cx,yy-cy)
top_,low_=np.median(M[722:738,556:600,:3].reshape(-1,3),0),np.median(M[846:872,528:548,:3].reshape(-1,3),0); surf=np.clip((yy-(800-oy)-5*np.sin(xx*.05))/2,0,1)[...,None]; col=top_*(1-surf)+low_*surf
rim_=np.clip((rr/R_-.80)/.2,0,1)[...,None]; col=col*(1-rim_*.75)+np.array([204,142,206])*rim_*.75; sh_=np.clip(((xx-cx)*.6+(yy-cy)*.8)/R_*2.2-.9,0,1)[...,None]; col=col*(1-.24*sh_); ink=np.clip((4.6-(R_-rr))/1.4+.5,0,1)[...,None]; col=col*(1-ink)+np.array(INK)*ink; W[...,:3]=np.clip(col,0,255); W[...,3]=np.clip(R_-rr+.5,0,1)*255
src_=M[oy:oy+330,ox:ox+280].copy(); vis=cv2.erode(pm(src_.shape,[(470,716),(520,702),(590,702),(632,716),(650,738),(634,752),(622,772),(598,800),(566,832),(540,866),(528,884),(516,880),(508,858),(486,846),(468,850),(462,820),(462,780),(464,744)],(ox,oy)),np.ones((9,9))).astype(np.float32)/255; vis=cv2.GaussianBlur(vis,(25,25),0)*np.clip((R_-7-rr)/6,0,1); W=comp(W,src_,vis)
for (u,v,q) in ((.38,.30,30),(.10,.62,22),(-.30,.66,26),(.56,-.02,20)): b=cv2.resize(PB,(q,q),interpolation=cv2.INTER_AREA); x=int(cx+u*R_-q/2); y=int(cy+v*R_-q/2); W[y:y+q,x:x+q]=over_(W[y:y+q,x:x+q],b)
hc=551-ox; half=src_.copy(); half[:,:hc]=0; w2=half[:,hc:min(280,hc+70)]; half[:,hc-w2.shape[1]:hc]=w2[:,::-1]
RH=[(551,629),(570,631),(585,636),(585,650),(568,656),(567,664),(600,667),(614,675),(612,697),(590,703),(551,706)]; CAP=RH+[(1102-x,y) for x,y in RH[::-1]]
cap=finish(half,pm(half.shape,CAP,(ox,oy)),3.4); W=over_(W,cap); ys,xs=np.where(W[...,3]>8); W=W[ys.min():ys.max()+1,xs.min():xs.max()+1]; out['fxFlask']=small(W,(round(W.shape[1]*.6),round(W.shape[0]*.6)))
# drops and splinters in the same glass and ink
def drops(c):
    r_=np.random.RandomState(12)
    for k in range(11): a=2*math.pi*(k+.55*r_.rand())/11; L=34+30*r_.rand(); w=3.2+5.2*r_.rand(); c.save(); c.translate(76,76); c.rotate(a); c.move_to(L-18,0); c.curve_to(L-8,-w,L+7,-w-1,L+10,0); c.curve_to(L+7,w+1,L-8,w,L-18,0); c.close_path(); gr=cairo.LinearGradient(0,-w,0,w); gr.add_color_stop_rgb(0,.93,.78,.93); gr.add_color_stop_rgb(1,.60,.34,.64); c.set_source(gr); c.fill_preserve(); rgb(c,INK); c.set_line_width(2.4); c.stroke(); c.arc(L+2,-w*.3,2,0,7); rgb(c,(255,246,250)); c.fill(); c.restore()
out['fxPop']=canvas(152,152,drops)
def zed(c):
    c.set_line_join(cairo.LINE_JOIN_MITER); q=[(13,12),(58,10),(60,20),(30,46),(60,45),(58,59),(11,60),(10,50),(39,24),(12,25)]; c.move_to(*q[0]); [c.line_to(*p) for p in q[1:]]; c.close_path(); gr=cairo.LinearGradient(0,8,0,62); gr.add_color_stop_rgb(0,.90,.70,.88); gr.add_color_stop_rgb(1,.60,.36,.64); c.set_source(gr); c.fill_preserve(); rgb(c,INK); c.set_line_width(5); c.stroke(); line(c,3,[(17,17),(48,15)],(250,226,244))
out['fxZ']=canvas(70,72,zed)
def shard(c): q=[(6,24),(19,4),(33,14),(25,34)]; c.move_to(*q[0]); [c.line_to(*p) for p in q[1:]]; c.close_path(); gr=cairo.LinearGradient(6,4,30,34); gr.add_color_stop_rgb(0,.90,.96,.90); gr.add_color_stop_rgb(1,.52,.68,.58); c.set_source(gr); c.fill_preserve(); rgb(c,INK); c.set_line_width(2.8); c.stroke(); line(c,2.4,[(13,21),(20,10)],(255,255,250))
out['fxShard']=canvas(38,38,shard)
names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
