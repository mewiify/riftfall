# Cut Lancer for motion from her approved Eclipse Knight parts (Eclipse/Parts.png, Expressions.png), laid back over the full-size portrait.
# Every expression is painted. The golden light is lifted from her earlier painted lunge (Shortlist-16A/Atlas.png), the eclipse from her own spear.
import json, math, os, sys, zipfile, io, numpy as np, cv2, rectpack
from PIL import Image
HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(HERE,'../../../..')); H=ROOT+'/art/HeroSheets/'
load=lambda f:np.array(Image.open(f).convert('RGBA')); P,X,OLD,M=load(H+'Lancer/Eclipse/Parts.png'),load(H+'Lancer/Eclipse/Expressions.png'),load(H+'Lancer/Shortlist-16A/Atlas.png'),load(ROOT+'/art/UnitPortraits/Lancer.png')
F=.54; Z=1440; INK=(26,15,17); BLACK=(64,50,58); DARK=(46,35,42); GOLD=(236,176,92); HAIR=(176,144,170); out={}; box={}
def warp(i,A,size=(Z,Z)):
    i=i.astype(np.float32); i[...,:3]*=i[...,3:4]/255; o=cv2.warpAffine(i,np.float32(A),size,flags=cv2.INTER_CUBIC); a=np.clip(o[...,3:4],0,255); o[...,:3]=np.where(a>1,o[...,:3]*255/np.maximum(a,1),0); return np.dstack([np.clip(o[...,:3],0,255),a]).astype(np.uint8)
def onto(s,b,k,r,tx,ty): x,y,w,h=b; c,d=k*math.cos(math.radians(r)),k*math.sin(math.radians(r)); return warp(s[y:y+h,x:x+w],[[c,-d,tx],[d,c,ty]])
# where each approved part sits on the portrait: box on its sheet, scale, turn, place
BRAID=onto(P,(447,16,350,395),1.614,-7.9,166.6,243.8); CAPE=onto(P,(829,75,400,321),1.773,-.9,102.4,649); BODY=onto(P,(88,443,284,377),1.42,0,562.4,621.1); ARML=onto(P,(473,458,267,324),1.092,.3,511.4,604.9); ARMR=onto(P,(875,493,331,224),1.068,-7,802.3,662.7); LEGL=onto(P,(80,852,228,381),1.219,1.7,502.4,871.9); LEGR=onto(P,(514,849,244,377),1.183,1.7,776.5,885.2); SPEAR=onto(P,(842,846,394,388),2.124,-21,606.9,482)
FACES=[onto(X,(x,y,537,h),.9775,0,473.5,159) for x,y,h in ((59,31,543),(686,30,544),(59,658,543),(686,658,543))]
def poly(pts): m=np.zeros((Z*4,Z*4),np.uint8); cv2.fillPoly(m,[np.round(np.array(pts)*4).astype(np.int32)],255); return cv2.GaussianBlur(cv2.resize(m,(Z,Z),interpolation=cv2.INTER_AREA),(3,3),0).astype(np.float32)/255
def disc(x,y,r,col=BLACK,ink=4):
    yy,xx=np.mgrid[0:Z,0:Z]; d=np.hypot(xx-x,yy-y); a=np.clip(r-d+.5,0,1); t=np.clip(d-(r-ink)+.5,0,1)[...,None]; return np.dstack([np.array(col)*(1-t)+np.array(INK)*t,a*255]).astype(np.uint8)
def flat(pts,col): return np.dstack([np.full((Z,Z,3),col,np.uint8),(poly(pts)*255).astype(np.uint8)])
def line(im,pts,col,w):
    m=np.zeros((Z*2,Z*2),np.uint8); cv2.polylines(m,[np.round(np.array(pts)*2).astype(np.int32)],False,255,w*2,cv2.LINE_AA); a=cv2.resize(m,(Z,Z),interpolation=cv2.INTER_AREA)[...,None]/255.; o=im.astype(np.float32); o[...,:3]=o[...,:3]*(1-a)+np.array(col)*a; o[...,3:]=np.maximum(o[...,3:],a*255); return o.astype(np.uint8)
def over(b,t): a=t[...,3:4]/255.; c=b[...,3:4]/255.; al=a+c*(1-a); return np.dstack([np.clip((t[...,:3]*a+b[...,:3]*c*(1-a))/np.maximum(al,1e-4),0,255),al*255]).astype(np.uint8)
def keep(im,pts,no=None): o=im.copy(); m=poly(pts); m=m if no is None else m*(1-poly(no)); o[...,3]=(o[...,3]*m).astype(np.uint8); return o
def small(im,to=None):
    f=im.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,to or (max(1,round(im.shape[1]*F)),max(1,round(im.shape[0]*F))),interpolation=cv2.INTER_AREA); f[...,:3]=np.where(f[...,3:4]>.5,f[...,:3]*255/np.maximum(f[...,3:4],.5),0); return np.clip(f,0,255).astype(np.uint8)
def crop(im): ys,xs=np.where(im[...,3]>10); x0,y0,x1,y1=xs.min(),ys.min(),xs.max()+1,ys.max()+1; return im[y0:y1,x0:x1],x0,y0
def done(n,*layers,drop=300):
    im=layers[0]
    for l in layers[1:]: im=over(im,l)
    k,l,s,_=cv2.connectedComponentsWithStats((im[...,3]>40).astype(np.uint8)); im=im.copy()
    for j in range(1,k):
        if s[j,4]<drop: im[...,3][cv2.dilate((l==j).astype(np.uint8),np.ones((5,5)))>0]=0
    c,x,y=crop(im); out[n]=small(c); box[n]=[float(x+c.shape[1]/2),float(y+c.shape[0]/2),c.shape[1],c.shape[0]]
# --- cape: the bright folds in front, the dark lining behind them
FOLD=[(90,600),(700,600),(722,655),(722,715),(706,790),(680,860),(640,930),(600,1000),(560,990),(520,966),(478,985),(452,1035),(430,1090),(424,1215),(90,1230)]
done('CapeB',keep(over(flat([(716,700),(560,900),(420,960),(330,1040),(350,1120),(430,1160),(480,1150),(560,1100),(720,900)],DARK),CAPE),[(724,640),(830,640),(830,1240),(400,1240),(330,1130),(330,1030),(420,950),(560,880),(700,760)])); done('CapeA',keep(CAPE,FOLD))
# --- braid: four links, each lying over the one above it
done('BraidA',keep(BRAID,[(470,180),(770,180),(770,370),(640,385),(622,425),(590,470),(500,450),(440,440),(395,400),(385,320)]))
done('BraidB',keep(BRAID,[(340,470),(352,415),(398,384),(430,402),(442,408),(478,386),(540,379),(592,388),(612,430),(604,490),(570,540),(540,560),(480,560),(400,560),(345,520)]))
done('BraidC',keep(BRAID,[(290,580),(300,530),(345,497),(378,506),(388,490),(430,463),(480,452),(532,458),(552,480),(580,540),(566,612),(530,645),(490,664),(452,674),(430,690),(350,670),(318,645)]))
done('BraidD',keep(BRAID,[(341,655),(346,606),(400,598),(455,622),(456,662),(444,690),(460,740),(444,800),(404,838),(320,880),(230,850),(236,770),(262,755),(272,690),(300,648),(336,632)]))
# --- legs: a round joint is painted under each plate, so nothing opens when the knee bends
def limb(n,im,pts,*joints): done(n,*([disc(*j) for j in joints]+[keep(im,pts)]))
done('ThighL',flat([(642,850),(775,850),(776,920),(735,1010),(700,1080),(640,1080),(628,1000),(630,920)],BLACK),disc(682,1035,46),keep(LEGL,[(600,870),(800,870),(800,960),(742,1030),(725,968),(640,980),(600,1000)]))
limb('ShinL',LEGL,[(560,1050),(590,1000),(640,962),(726,952),(748,1030),(745,1070),(720,1140),(640,1190),(628,1262),(612,1266),(600,1252),(572,1224),(530,1254),(508,1236),(545,1190),(552,1120)],(582,1212,30))
limb('BootL',LEGL,[(480,1350),(480,1290),(516,1232),(572,1204),(618,1250),(630,1350)],(574,1226,36))
done('ThighR',flat([(772,850),(900,850),(906,960),(930,1040),(910,1090),(850,1090),(800,1010),(774,950)],BLACK),disc(888,1050,46),keep(LEGR,[(760,870),(920,870),(925,990),(884,972),(828,1040),(760,1000)]))
limb('ShinR',LEGR,[(806,1070),(880,974),(925,990),(946,1020),(944,1080),(950,1110),(946,1180),(980,1225),(976,1244),(950,1230),(910,1278),(868,1250),(876,1215),(830,1160),(815,1110)],(918,1222,30))
limb('BootR',LEGR,[(850,1350),(850,1270),(872,1234),(906,1254),(948,1212),(980,1236),(1064,1310),(1064,1350)],(924,1238,36))
# --- skirt, with the cloth behind the sun banner painted in, the banner on its own, and the chest down to the belt
BAN=[(775,846),(864,846),(930,1134),(884,1112),(828,1168),(772,1112),(697,1152)]
back=flat([(716,806),(846,806),(884,860),(948,1000),(950,1040),(912,1108),(800,1122),(702,1112),(612,1052),(640,930)],BLACK)
for a,b,q in (((772,880),(740,1090),(48,36,42)),((800,880),(790,1100),(80,64,72)),((830,880),(845,1100),(48,36,42)),((858,880),(890,1080),(80,64,72))): back=line(back,[a,b],q,5)
back=line(line(back,[(698,1112),(800,1118),(912,1100)],INK,18),[(698,1108),(800,1114),(912,1096)],GOLD,10)
low=BODY.copy(); low[...,3]=np.where(poly([(500,600),(1000,600),(1000,835),(868,842),(846,850),(819,889),(792,850),(752,840),(690,832),(500,835)])>.5,0,low[...,3])
hole=keep(low,[(500,800),(1000,800),(1000,1200),(500,1200)],[(764,840),(872,840),(940,1140),(884,1112),(828,1172),(772,1112),(690,1160)]); done('Skirt',back,hole); done('Banner',flat([(776,820),(862,820),(870,870),(768,870)],(238,214,200)),keep(BODY,BAN,[(700,780),(1000,780),(1000,840),(846,850),(819,889),(792,850),(700,840)]))
done('Torso',flat([(700,780),(860,780),(864,842),(700,836)],BLACK),keep(BODY,[(600,600),(1000,600),(1000,846),(872,846),(848,852),(819,892),(790,852),(750,844),(686,838),(600,830)]))
# --- the neck her portrait leaves out: her own cheek, in the shadow of the chin, going down behind the front of the collar
done('Collar',keep(BODY,[(700,628),(712,630),(740,640),(770,648),(786,645),(796,640),(796,672),(790,682),(742,668),(700,656)]))
yy,xx=np.mgrid[0:Z,0:Z].astype(np.float32); sk=cv2.remap(FACES[0],800+(xx-756)*.55,560+(yy-620)*.35,cv2.INTER_LINEAR)[...,:3].astype(np.float32); sh=np.clip((yy-596)/60,0,1)[...,None]*.14+.70+np.clip((xx-728)/60,0,1)[...,None]*.10
nk=np.dstack([np.clip(sk*sh*np.array([1,.94,.92]),0,255),poly([(716,570),(806,570),(803,600),(795,622),(792,664),(712,664),(716,620)])*255]).astype(np.uint8); nk=line(nk,[(806,572),(803,600),(795,622),(792,662)],(52,22,18),6); nk=line(nk,[(716,570),(716,620),(712,662)],(52,22,18),6); done('Neck',nk)
# --- arms
PADL=[(536,714),(536,640),(590,596),(660,592),(730,625),(760,700),(738,726),(700,738),(668,728),(646,708),(614,694),(590,694),(568,702),(554,716)]
done('PadL',keep(ARML,PADL)); CUFF=[(552,880),(549,846),(560,812),(584,788),(622,778),(650,790),(662,815),(668,850)]
done('UpperL',disc(632,690,66),disc(592,828,50),keep(ARML,[(480,680),(560,690),(760,690),(740,760),(660,790),(640,790),(622,790),(584,800),(560,830),(552,860),(520,860),(480,830)],[(556,712),(572,700),(596,690),(620,692),(652,708),(672,726),(700,734),(742,722),(760,690),(760,600),(560,600),(540,690),(544,706)]))
done('ForeL',disc(594,830,46),keep(ARML,CUFF+[(700,846),(760,846),(816,880),(816,970),(700,975),(600,905),(552,880)]))
done('PadR',keep(ARMR,[(806,760),(806,715),(850,675),(885,646),(924,652),(938,690),(934,745),(900,728),(868,718),(848,722),(840,752)]))
done('UpperR',disc(882,712,42),disc(904,814,45),keep(ARMR,[(836,712),(930,712),(930,770),(940,800),(930,850),(912,864),(886,862),(850,790)]))
done('ForeR',disc(904,814,45),keep(ARMR,[(904,768),(950,770),(1000,762),(1060,745),(1060,700),(1180,700),(1190,830),(1080,850),(985,890),(945,884),(904,864)]))
# --- spear, stood upright: the sharp blade from the portrait, the haft from the parts sheet
ang=math.degrees(math.atan2(480,1065))
def upright(i): A=cv2.getRotationMatrix2D((1111,772),ang,1); A[:,2]+=(720-1111,840-772); return warp(i,A)
U,V=upright(M),upright(SPEAR); s=V.copy(); s[:752]=U[:752]; s[...,3]=(s[...,3]*poly([(560,170),(880,170),(880,790),(790,800),(790,1370),(660,1370),(660,800),(560,800)])).astype(np.uint8); done('Staff',s)
# --- head, the two loose curls, and her painted expressions
TL=[(700,596),(730,580),(778,580),(782,612),(762,642),(740,652),(738,664),(768,662),(756,700),(700,700),(680,650),(696,622),(722,614)]; TR=[(905,590),(990,590),(985,630),(945,668),(962,672),(950,706),(890,706),(886,650),(922,630)]
hd=FACES[0].copy(); hd[...,3]=(hd[...,3]*(1-poly([(676,628),(722,617),(776,622),(790,720),(670,720)]))*(1-poly([(886,628),(1000,622),(1000,720),(880,720)]))).astype(np.uint8); done('Head',hd); done('TailL',keep(FACES[0],TL)); done('TailR',keep(FACES[0],TR))
SKIN=[(724,470),(760,474),(800,455),(850,428),(884,430),(925,434),(946,470),(952,540),(925,600),(872,634),(784,612),(778,580),(752,540)]
def face(n,im):
    d=(np.abs(im[...,:3].astype(int)-FACES[0][...,:3]).sum(2)>40)&(im[...,3]>200); d=cv2.morphologyEx((d&(poly(SKIN)>.5)).astype(np.uint8),cv2.MORPH_OPEN,np.ones((2,2))); m=cv2.GaussianBlur(cv2.dilate(d,np.ones((19,19))).astype(np.float32),(7,7),0); m=m*poly([(600,424),(1000,424),(1000,556),(934,556),(919,588),(872,623),(788,601),(772,560),(600,560)]); o=im.copy(); o[...,3]=np.clip(m*im[...,3],0,255).astype(np.uint8); done(n,o,drop=30)
def halves(a,b): y=np.clip((np.mgrid[0:Z,0:Z][0]-556)/6,0,1)[...,None]; return (a*(1-y)+b*y).astype(np.uint8)
face('FaceShut',FACES[1]); face('FaceShout',FACES[2]); face('FaceSmirk',FACES[3]); face('FaceHurt',halves(FACES[1],FACES[2])); face('FaceCalm',halves(FACES[1],FACES[3]))
# golden light from her painted lunge (Atlas.png), without the knight in it
def light(n,x0,y0,x1,y1,hole=None,k=2.,to=None):
    i=OLD[y0:y1,x0:x1].astype(np.float32).copy(); r,g,b=i[...,0],i[...,1],i[...,2]; a=i[...,3]*np.clip((r-b-22)/40,0,1)*np.clip((r-110)/60,0,1); a=np.maximum(a,i[...,3]*(r>236)*(g>225)*(b>150))
    if hole is not None: m=np.zeros(a.shape,np.uint8); [cv2.fillPoly(m,[np.array(h,np.int32)-(x0,y0)],255) for h in hole]; a=a*(1-cv2.GaussianBlur(m.astype(np.float32),(3,3),0)/255)
    i[...,3]=a; i=np.clip(i,0,255).astype(np.uint8); i[...,:3]=cv2.inpaint(i[...,:3],(a<30).astype(np.uint8)*255,3,cv2.INPAINT_TELEA); ys,xs=np.where(a>24); i=i[ys.min():ys.max()+1,xs.min():xs.max()+1]; w,h=to or (round(i.shape[1]*k),round(i.shape[0]*k)); f=i.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=np.clip(cv2.resize(f,(w,h),interpolation=cv2.INTER_CUBIC),0,255); f[...,:3]=np.where(f[...,3:4]>1,f[...,:3]*255/np.maximum(f[...,3:4],1),0); out[n]=np.clip(f,0,255).astype(np.uint8)
light('fxComet',164,372,274,460,[[(164,372),(182,372),(180,386),(200,400),(226,404),(230,410),(230,424),(200,424),(200,448),(178,448),(176,430),(164,430)]],1.8)
light('fxArc',42,484,134,512,[[(42,484),(70,484),(62,502),(42,504)],[(80,484),(110,484),(100,494),(84,496)]],1.6); light('fxFlare',10,360,42,382,None,2); light('fxSpark',212,441,236,460,None,1.6)
# her eclipse: a dark sun, with tongues of that same painted light standing out all the way round it
def tongue(s,a,r,k): h,w=s.shape[:2]; c=np.zeros((Z,Z,4),np.uint8); c[720-h//2:720-h//2+h,720:720+w]=s; A=cv2.getRotationMatrix2D((720,720),0,k); A[0,2]+=r; return warp(warp(c,A),cv2.getRotationMatrix2D((720,720),a,1))
fl=out['fxFlare']; h,w=fl.shape[:2]; b=np.zeros((120,120,4),np.uint8); b[60-h//2:60-h//2+h,60-w//2:60-w//2+w]=fl; fl,_,_=crop(cv2.warpAffine(b,cv2.getRotationMatrix2D((60,60),-37,1),(120,120),flags=cv2.INTER_CUBIC)); n_,l_,s_,_=cv2.connectedComponentsWithStats((fl[...,3]>30).astype(np.uint8)); fl[...,3]=np.where(cv2.dilate((l_==1+np.argmax(s_[1:,4])).astype(np.uint8),np.ones((3,3)))>0,fl[...,3],0); fl=crop(fl)[0]; fl=cv2.resize(fl,(fl.shape[1],round(fl.shape[0]*1.7)),interpolation=cv2.INTER_CUBIC); fl[...,:3]=np.clip(fl[...,:3]*np.array([1.06,.98,.78]),0,255); e=np.zeros((Z,Z,4),np.uint8)
for j in range(30): e=over(e,tongue(fl,j*12+5*math.sin(j*2.4),54,[1.62,.92,1.2,1,1.4,.95][j%6]*(1+.07*math.sin(j*1.7))))
yy,xx=np.mgrid[0:Z,0:Z]; d=np.hypot(xx-720,yy-720); ln=np.array([255,246,214]); og=np.array([255,186,72]); t=np.clip((d-78)/26,0,1)[...,None]; e=over(np.dstack([ln*(1-t)+og*t,255*np.clip(1-(d-76)/40,0,1)**2*.9]).astype(np.uint8),e)
sh=np.clip((np.hypot(xx-742,yy-742))/110,0,1)[...,None]; disk=np.array([44,30,48])*(1-sh)+np.array([84,62,86])*sh; rim=np.clip((d-70)/7,0,1)[...,None]; e=over(e,np.dstack([disk*(1-rim)+ln*rim,255*np.clip(79-d,0,1)]).astype(np.uint8)); c,_,_=crop(e); out['fxEclipse']=small(c,(216,216))
A_=zipfile.ZipFile(H+'Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(A_.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); PF,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(PF,x,y,128,128,(70,70)); q[...,:3]=np.clip(q[...,:3].astype(int)+40,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(PF,724,0,160,160,(64,64))
names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
Image.fromarray(sheet).save(HERE+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(HERE+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print({k:[round(v) for v in b] for k,b in box.items()}); print({k:regs[k][2:] for k in regs if k.startswith('fx')})
