# Recut the Whistler from the full-size portrait: hat and feathers, braid, scarf, sling, whistle arm, legs, and Grumble with wings.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/Falconer.png').convert('RGBA')); F=.62
INK=(24,14,22); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
SKIN,OLIVE,BROWN,ORANGE,RUST,CREAM,DARK=(232,170,144),(92,78,56),(96,64,52),(196,96,34),(164,82,52),(238,218,194),(34,26,28)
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
UPPER=[(598,730),(650,762),(686,790),(684,850),(655,868),(625,858),(588,866),(556,838),(556,812),(576,768)]
FORE=[(584,866),(600,855),(645,856),(656,868),(654,900),(660,925),(660,950),(645,976),(600,972),(582,945),(586,905)]
HAND=[(940,528),(941,514),(952,510),(1020,526),(1042,541),(1046,553),(1070,558),(1086,600),(1086,645),(1076,682),(1086,724),(1062,768),(1012,780),(1000,742),(994,672),(1004,658),(1010,630),(1006,604),(990,600),(978,585),(974,565),(976,548)]
SLING=[(697,640),(716,634),(748,682),(790,738),(836,764),(882,774),(912,772),(944,758),(968,730),(984,692),(1000,700),(1020,740),(1027,790),(1020,850),(1004,900),(972,934),(920,956),(868,957),(818,948),(764,914),(728,868),(706,822),(700,760)]
OWL=[(777,700),(784,674),(802,652),(832,641),(872,636),(906,648),(926,664),(938,652),(944,684),(938,702),(944,730),(934,752),(900,764),(850,758),(800,742),(784,722)]
SCARF=[(622,546),(648,529),(700,522),(758,529),(852,511),(872,512),(922,548),(925,566),(943,588),(940,602),(912,616),(898,636),(884,643),(832,640),(798,655),(768,640),(722,620),(682,611),(614,656),(603,622),(608,610),(642,590),(634,572)]
PONCHO=[(544,754),(560,720),(600,670),(646,620),(690,602),(702,640),(710,700),(714,770),(712,814),(690,802),(650,764),(600,731),(577,742),(562,777),(546,768)]
FR=[(394,332),(404,290),(440,230),(490,194),(560,189),(622,205),(660,236),(690,262),(660,262),(600,267),(536,277),(470,297),(420,312),(404,348)]
FW=[(434,180),(444,150),(480,115),(540,97),(600,101),(618,104),(652,136),(678,168),(690,225),(694,262),(655,251),(612,234),(553,190),(480,152),(442,182)]
BADGE=[(692+42*math.cos(a/9*math.pi),263+40*math.sin(a/9*math.pi)) for a in range(18)]
cut('Upper',UPPER,under(lambda c:poly(c,[(590,700),(700,700),(690,860),(560,850)],(222,190,170)),grown(PONCHO,5)))
cut('Fore',FORE)
# the cord is redrawn as its own strand, so take it off the hand and the sling
rope=np.zeros(S0,np.uint8); cv2.polylines(rope,[np.array(l) for l in ([(992,606),(990,650),(984,690),(972,730),(956,770),(938,806)],[(990,602),(975,636),(950,662),(930,672)])],False,255,17); T=M.copy(); T[...,:3]=cv2.inpaint(M[...,:3].copy(),rope,7,cv2.INPAINT_TELEA)
cut('Hand',HAND)
cut('Sling',SLING,T)
def nest(c): poly(c,[(690,600),(640,740),(596,930),(700,940),(1000,900),(960,600)],(78,54,46)); line(c,4,[(668,790),(660,905)],(52,36,32)); poly(c,[(690,600),(960,600),(1010,700),(1010,920),(800,960),(660,905),(690,820)],(84,58,48)); poly(c,[(700,640),(800,650),(790,760),(700,800)],(66,70,56)); poly(c,[(748,670),(800,640),(940,640),(990,690),(975,790),(790,790)],DARK)
cut('Torso',[(604,918),(616,860),(632,790),(660,690),(690,610),(850,600),(930,625),(985,680),(1004,720),(1012,800),(1008,890),(980,930),(860,950),(760,942)],under(nest,grown(SLING,7)|grown(OWL,9)|grown(SCARF,7)|grown(HAND,5)|(dil(rope,5)>0)|grown(UPPER,7)|grown(FORE,7)))
cut('Poncho',PONCHO,under(lambda c:poly(c,[(600,680),(650,600),(720,600),(714,700)],(112,96,64)),grown(SCARF,7)))
cut('Scarf',SCARF)
def skirt(c): poly(c,[(590,850),(1010,850),(1010,970),(800,1000),(590,985)],(70,48,42)); poly(c,[(590,930),(660,925),(660,962),(590,975)],(188,136,108)); 
cut('Skirt',[(610,870),(1012,870),(1022,975),(1014,980),(994,964),(976,990),(993,1052),(922,1112),(914,1012),(866,1012),(863,1084),(830,1098),(808,1086),(812,1000),(806,985),(792,1023),(655,966),(608,962)],under(skirt,grown(SLING,7)|grown(FORE,9)|grown(UPPER,7)))
cut('Tail',[(555,770),(640,780),(640,960),(580,985),(572,1020),(532,1062),(529,1154),(494,1152),(438,1118),(468,1066),(462,1050),(360,985),(394,935),(430,880),(520,812)],under(lambda c:(poly(c,[(550,760),(660,760),(650,980),(560,1010),(520,900)],ORANGE),poly(c,[(600,780),(620,780),(600,980),(580,990)],(150,68,28))),grown(UPPER,7)|grown(FORE,7)|grown(PONCHO,7)))
cut('Braid',[(470,560),(486,505),(530,486),(562,518),(610,512),(662,522),(645,560),(645,600),(608,625),(606,660),(590,668),(578,692),(548,700),(522,732),(468,692),(478,662),(486,656),(452,630),(448,600),(462,594),(485,618),(490,600),(508,585),(482,580)],under(lambda c:poly(c,[(560,520),(690,500),(690,640),(600,650)],(104,56,46)),grown(SCARF,7)|grown([(500,480),(530,488),(562,515),(520,500)],3)))
cut('BraidEnd',[(350,758),(406,660),(426,652),(472,688),(522,728),(545,790),(505,842),(440,858),(390,830)],under(lambda c:poly(c,[(474,676),(528,712),(520,760),(460,740)],(112,58,46)),grown([(478,660),(545,692),(522,730),(470,694)],5)))
def boot(c): poly(c,[(600,1090),(700,1090),(698,1190),(596,1190)],(206,164,140)); poly(c,[(800,1090),(905,1090),(905,1190),(796,1190)],(206,164,140))
PN=[(588,975),(700,968),(812,1012),(796,1060),(778,1110),(769,1165),(738,1181),(702,1187),(690,1162),(640,1146),(592,1168),(558,1136),(576,1110),(592,1092),(582,1082),(610,1030),(588,1006)]
PF=[(790,1010),(960,1000),(962,1085),(968,1130),(946,1152),(910,1166),(892,1150),(850,1146),(800,1156),(770,1136),(780,1105),(788,1070)]
cut('BootN',[(580,1200),(592,1160),(600,1095),(698,1095),(706,1178),(692,1212),(694,1236),(697,1296),(704,1300),(702,1330),(640,1341),(568,1336),(564,1300),(574,1290),(578,1240)],under(boot,grown(PN,5)))
cut('BootF',[(786,1180),(796,1150),(798,1095),(905,1095),(910,1190),(918,1225),(955,1240),(972,1272),(980,1282),(979,1310),(900,1320),(862,1312),(788,1306),(788,1274),(796,1270),(800,1215)],under(boot,grown(PF,5)))
cut('PantN',PN,under(lambda c:poly(c,[(585,960),(820,960),(800,1060),(600,1040)],(84,70,52)),grown([(655,900),(812,950),(792,1026),(655,968)],5)|grown(FORE,7)))
cut('PantF',PF,under(lambda c:poly(c,[(780,980),(980,980),(970,1120),(780,1110)],(82,68,50)),grown([(806,940),(870,940),(866,1090),(830,1102),(804,1090)],5)|grown([(860,940),(965,940),(996,1052),(920,1116),(910,1016),(860,1016)],7)|grown(PN,5)))
# --- hat, hair and face without the feathers; more face under the scarf
def crown(c): poly(c,[(545,320),(575,255),(610,200),(660,165),(730,155),(740,300),(600,320)],(112,94,68)); poly(c,[(552,310),(576,262),(640,235),(740,205),(740,262),(650,296)],(146,66,50)); line(c,4,[(576,262),(640,235),(740,205)]); poly(c,[(690,500),(930,500),(915,600),(760,610),(690,580)],SKIN); poly(c,[(560,490),(720,490),(720,590),(600,560)],(110,58,46)); poly(c,[(905,500),(950,490),(945,560),(915,590)],(90,48,42))
cut('Head',[(396,416),(398,394),(420,368),(470,338),(522,330),(552,303),(566,272),(592,232),(640,185),(672,166),(725,158),(750,143),(790,121),(832,140),(877,191),(930,186),(952,200),(950,220),(966,210),(1000,240),(996,265),(1026,268),(1056,290),(1060,310),(1050,342),(1022,394),(1006,412),(1016,426),(992,450),(972,452),(974,480),(942,506),(948,530),(938,558),(914,592),(860,604),(760,604),(700,580),(640,570),(600,546),(560,532),(528,497),(500,502),(450,477),(408,440)],under(crown,grown(FR,5)|grown(FW,5)|grown(SCARF,7)|grown(HAND,5)))
cut('FeatherR',FR,under(lambda c:poly(c,[(600,215),(700,240),(700,268),(600,266)],(150,68,50)),grown(FW,5)|grown(BADGE,3))); cut('FeatherW',FW,under(lambda c:poly(c,[(660,200),(700,230),(700,266),(650,250)],(214,186,166)),grown(BADGE,3))); cut('Badge',[(round(x),round(y)) for x,y in BADGE])
# --- faces: only the eyes show, so only the eyes change
X0,Y0,X1,Y1=712,412,932,512; near=[(722,424),(745,424),(800,431),(824,444),(818,470),(806,496),(784,497),(748,482),(730,462)]; far=[(870,452),(884,446),(924,450),(912,470),(906,500),(890,504),(870,490)]
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def face(n,fn):
    im=M[Y0:Y1,X0:X1].copy(); mk=np.zeros(im.shape[:2],np.uint8)
    for a in (near,far): cv2.fillPoly(mk,[np.array(a)-np.array([X0,Y0])],255)
    im[...,:3]=np.median(M[478:505,826:866,:3].reshape(-1,3),0); im[...,3]=cv2.GaussianBlur(mk,(3,3),0); o=over_(im,canvas(X1-X0,Y1-Y0,lambda c:(c.translate(-X0,-Y0),fn(c)))); out[n]=small(o); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
def shut(c): line(c,7,[(734,454),(756,474),(796,478),(818,462)]); line(c,6,[(874,472),(884,486),(900,484),(910,470)])
def happy(c): line(c,7.5,[(738,478),(756,440),(798,444),(814,482)]); line(c,6.5,[(874,488),(882,456),(902,458),(910,488)])
def hurt(c): line(c,7.5,[(740,446),(808,466),(742,488)]); line(c,6.5,[(912,456),(876,474),(910,492)])
face('FaceShut',shut); face('FaceHappy',happy); face('FaceHurt',hurt)
# --- drawn pieces
def sleeve(c): c.new_path(); c.arc(36,36,31,math.pi,0); c.line_to(67,96); c.arc(36,96,31,0,math.pi); c.close_path(); rgb(c,(222,190,170)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(8,44),(22,34),(24,100),(10,96)],(186,150,134))
out['Sleeve']=small(canvas(72,132,sleeve))
def shin(c): c.rectangle(4,4,92,112); rgb(c,(200,158,136)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(8,8),(30,8),(26,112),(8,112)],(166,124,108))
out['Shin']=small(canvas(100,120,shin))
def cord(c): c.rectangle(3,3,74,10); rgb(c,(222,168,74)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.4); c.stroke(); [line(c,2,[(x,12),(x+7,4)],(140,92,40)) for x in range(8,74,11)]
out['Cord']=canvas(80,16,cord)
# --- Grumble: the painted head on a round body with feet, wings of his own, and seen from above in a dive
def belly(c):
    for x in (838,888): [line(c,9,[(x,846),(x+d,868)],INK) for d in (-12,0,12)]; [line(c,5,[(x,846),(x+d,866)],(226,160,60)) for d in (-12,0,12)]
    c.save(); c.translate(863,772); c.scale(86,80); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,RUST); c.fill_preserve(); rgb(c,INK); c.set_line_width(5); c.stroke()
    c.save(); c.translate(868,786); c.scale(56,58); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,CREAM); c.fill(); [line(c,3,[(x-7,y),(x,y+6),(x+7,y)],(196,150,120)) for y,xs in ((790,(846,870,894)),(808,(858,882)),(824,(870,))) for x in xs]
cut('fxOwl',[(772,700),(784,672),(802,650),(832,639),(872,634),(906,646),(926,662),(940,648),(948,684),(952,730),(956,780),(930,836),(912,850),(912,874),(820,874),(820,850),(790,830),(772,780)],under(belly,~grown(OWL,1)|(dil(rope,3)>0)),3)
def wing(side):
    def f(c):
        if side<0: c.translate(170,0); c.scale(-1,1)
        for i,(a,L) in enumerate(((38,96),(22,118),(6,134),(-10,142),(-25,140))): c.save(); c.translate(22,72); c.rotate(math.radians(a)); c.move_to(0,-13); c.curve_to(L*.5,-19,L*.9,-14,L,0); c.curve_to(L*.9,15,L*.5,17,0,13); c.close_path(); rgb(c,(118,58,42) if i%2 else (136,68,46)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(L*.74,-8),(L*.92,-6),(L*.95,2),(L*.74,8)],CREAM); c.restore()
        c.move_to(8,66); c.curve_to(20,30,80,24,108,40); c.curve_to(96,72,50,96,16,92); c.close_path(); rgb(c,(190,98,56)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.6); c.stroke(); [line(c,2.6,[(x,y),(x+8,y+8),(x+18,y+3)],(118,58,42)) for x,y in ((34,52),(58,48),(44,70),(70,64))]
    return f
out['fxWingR']=small(canvas(170,150,wing(1))); out['fxWingL']=small(canvas(170,150,wing(-1)))
def flyer(sw,ln): # from above, nose to the right, the same top and bottom
    def f(c):
        c.translate(92,90)
        for s in (1,-1):
            for i in range(5): a=math.radians(sw+i*11); L=ln*(1-.09*i); c.save(); c.scale(1,s); c.move_to(14-6*i,8); x,y=14+math.cos(a)*L-4*i,10+math.sin(a)*L; c.line_to(x+8,y-2); c.line_to(x-9,y+5); c.line_to(-4-7*i,10); c.close_path(); rgb(c,(136,68,46) if i%2 else (118,58,42)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.6); c.stroke(); c.restore()
            c.save(); c.scale(1,s); poly(c,[(24,6),(14+math.cos(math.radians(sw))*ln*.62,8+math.sin(math.radians(sw))*ln*.62),(-14,12)],(190,98,56),3.4); c.restore()
        poly(c,[(-28,-10),(-74,-20),(-66,0),(-74,20),(-28,10)],(118,58,42),3.8); c.save(); c.scale(44,23); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,RUST); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
        poly(c,[(56,-6),(74,0),(56,6)],(240,180,60),3); c.arc(40,0,20,0,2*math.pi); rgb(c,(178,90,56)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke(); [poly(c,[(34,s*5),(56,s*7),(38,s*15)],CREAM) for s in (1,-1)]
    return f
for i,(a,b) in enumerate(((78,74),(100,72),(142,80))): out['fxFly%d'%i]=canvas(180,180,flyer(a,b))
# --- effects (white ones are tinted when drawn)
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+24,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(140,140)); out['fxBurst']=g(P,0,0,256,256,(120,120)); out['fxStreak']=g(BT,304,972,256,32,(130,16))

def feather(c): c.move_to(6,18); c.curve_to(26,0,66,0,86,16); c.curve_to(64,32,28,34,6,18); c.close_path(); rgb(c,(190,98,56)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.2); c.stroke(); poly(c,[(62,8),(84,16),(62,25)],CREAM); line(c,2.4,[(2,18),(74,17)],(92,48,38))
out['fxFeather']=canvas(90,34,feather)
def mark(c): # what Grumble has seen: a ring with four talons closing in
    c.arc(60,60,44,0,2*math.pi); rgb(c,(255,255,255)); c.set_line_width(7); c.stroke()
    for k in range(4): c.save(); c.translate(60,60); c.rotate(math.pi/4+k*math.pi/2); c.move_to(56,-9); c.curve_to(40,-8,28,-4,18,0); c.curve_to(30,8,44,11,56,9); c.close_path(); rgb(c,(255,255,255)); c.fill(); c.restore()
    c.arc(60,60,7,0,2*math.pi); c.fill()
out['fxMark']=canvas(120,120,mark)
def wave(c): c.arc(-20,60,78,-.62,.62); rgb(c,(255,255,255)); c.set_line_width(9); c.stroke()
out['fxWave']=canvas(66,120,wave)
def claw(c):
    for o in (0,34,68): c.move_to(14+o,8); c.curve_to(60+o,44,66+o,96,38+o,150); c.curve_to(48+o,96,42+o,52,14+o,8); c.close_path(); rgb(c,(255,255,255)); c.fill()
out['fxClaw']=canvas(140,156,claw)
names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
