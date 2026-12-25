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
# --- faces: her own painted lashes are lifted off the portrait and bent into each expression, over skin filled in behind them.
# Everything here is in portrait pixels x8, measured from (X0,Y0).
X0,Y0,X1,Y1=690,430,910,578; Q=8; W8,H8=(X1-X0)*Q,(Y1-Y0)*Q
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def m1(pts): return cv2.resize(cv2.fillPoly(np.zeros((H8,W8),np.uint8),[np.array(pts,np.int32)],255),(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA)>8
P1=M[Y0:Y1,X0:X1,:3].astype(np.float32); BIG=cv2.resize(M[Y0:Y1,X0:X1,:3],(W8,H8),interpolation=cv2.INTER_CUBIC)
LN=[(30,600),(170,508),(250,530),(740,345),(880,350),(935,420),(880,500),(765,482),(560,540),(300,642),(215,690)]; LF=[(1175,300),(1440,205),(1575,140),(1705,228),(1580,335),(1500,322),(1350,335),(1230,385),(1180,425)] # upper lashes
EN=[(30,606),(80,480),(170,480),(740,335),(890,345),(945,420),(885,505),(850,560),(835,690),(690,790),(530,805),(330,780),(190,700),(75,625)]; EF=[(1170,295),(1440,200),(1575,135),(1715,225),(1590,345),(1625,470),(1540,525),(1440,565),(1300,560),(1200,440)]; EM=[(1060,1040),(1080,930),(1190,825),(1255,830),(1258,930),(1200,1040),(1110,1072)]
CREASE=[(350,490),(560,345),(735,268),(790,300),(800,350),(740,370),(420,510)]
CN=[(84,440),(108,560),(150,665),(215,748)]; CF=[(1512,150),(1532,280),(1542,420),(1590,530)] # the edge of the face behind the lashes
HAIR_=(P1[...,2]>P1[...,1]+22)&(P1[...,2]>P1[...,0]*.78) # her fringe over the skin
def fill(img,hole,side): # smooth colour in from around the hole, never across the edge of the face
    r=img.copy(); k=~hole; [r.__setitem__((hole&s),img[(cv2.dilate((hole&s).astype(np.uint8),np.ones((9,9)))>0)&k&s&(img.sum(2)>230)].mean(0)) for s in side]
    for _ in range(1500):
        n=np.zeros_like(r); w=np.zeros(r.shape[:2]+(1,),np.float32)
        for s in side:
            s1=s.astype(np.float32)[...,None]*(((img.sum(2)>230)&~(HAIR_&(s is side[0])))|hole)[...,None]; a=sum(np.roll(r*s1,d,x) for x in(0,1) for d in(1,-1)); b=sum(np.roll(s1,d,x) for x in(0,1) for d in(1,-1)); h=(hole&s)[...,None]; n+=np.where(h,a,0); w+=np.where(h,b,0)
        r=np.where(w>0,n/np.maximum(w,1),r)
    return r
FACE=m1(CN+[(300,815),(440,830),(700,1180),(1300,1080),(1660,700)]+CF[::-1]+[(1500,0),(180,0)])
def plate(areas):
    h=np.zeros(P1.shape[:2],bool)
    for a in areas: h|=m1(a)
    h=dil(h.astype(np.uint8),3)>0; q=fill(P1,h,(FACE,~FACE)); e=canvas(W8,H8,lambda c:(line(c,34,CN),line(c,30,CF))); e=cv2.resize(e,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA); a=e[...,3:4]/255.*h[...,None]; return q*(1-a)+np.array(INK)*a,h
def lash(pts): m=cv2.fillPoly(np.zeros((H8,W8),np.uint8),[np.array(pts,np.int32)],255); L=BIG.astype(np.float32).mean(2); return np.dstack([np.full((H8,W8,3),(30,14,24),np.uint8),(np.clip((92-L)/50,0,1)*cv2.GaussianBlur(m,(5,5),0)).astype(np.uint8)])
UN,UF=lash(LN),lash(LF); yy,xx=np.mgrid[0:H8,0:W8].astype(np.float32)
MN=lambda x:610-(x-200)*.328; MF=lambda x:345-(x-1200)*.26 # middle of each painted lash
def bend(L,mid,at,s): # move the painted lash so its middle runs through the points in `at`
    p=np.array(at,float); f=np.polyfit(p[:,0],p[:,1],min(len(p)-1,3)); x=np.clip(xx,p[0,0],p[-1,0]); t=np.polyval(f,x)+np.where(xx>p[-1,0],np.polyval(np.polyder(f),p[-1,0])*(xx-p[-1,0])*.35,np.polyval(np.polyder(f),p[0,0])*(xx-p[0,0])*.35*(xx<p[0,0])); return cv2.remap(L,xx,(mid(xx)+(yy-t)/s).astype(np.float32),cv2.INTER_LINEAR,borderValue=(30,14,24,0))
def shape(c,pts): c.move_to(*pts[0]); [c.curve_to(*pts[i],*pts[i+1],*pts[i+2]) for i in range(1,len(pts),3)]; c.close_path()
def tint(c,y0,y1,cols):
    g=cairo.LinearGradient(0,y0,0,y1); [g.add_color_stop_rgba(p,q[0]/255,q[1]/255,q[2]/255,1) for p,q in cols]; c.set_source(g)
def openeye(c,white,x,y,rx,ry,px): # the same eye with the lid up: whites, iris and pupil carried on above the painted half
    c.save(); shape(c,white); tint(c,y-ry-20,y+ry,[(0,(188,158,164)),(.34,(200,172,176)),(.4,(240,224,222)),(1,(250,238,232))]); c.fill_preserve(); c.clip()
    c.save(); c.translate(x,y); c.rotate(-.12); c.scale(rx,ry); c.arc(0,0,1,0,7); c.restore(); tint(c,y-ry,y+ry,[(0,(112,62,46)),(.46,(160,98,54)),(.52,(216,138,56)),(.78,(242,166,68)),(1,(252,190,96))]); c.fill_preserve(); rgb(c,(62,26,34)); c.set_line_width(17); c.stroke()
    for a,l in ((.5,.3),(1.0,.36),(1.6,.3),(2.2,.36),(2.7,.28)): c.move_to(x+math.cos(a)*rx*.5,y+math.sin(a)*ry*.52); c.line_to(x+math.cos(a)*rx*(.5+l),y+math.sin(a)*ry*(.52+l)); rgb(c,(255,208,124),.42); c.set_line_width(15); c.stroke()
    c.save(); c.translate(px,y-6); c.rotate(-.12); c.scale(rx*.26,ry*.36); c.arc(0,0,1,0,7); c.restore(); rgb(c,(70,36,40)); c.fill()
    c.save(); c.translate(x-rx*.36,y-ry*.16); c.rotate(-.4); c.scale(rx*.17,ry*.1); c.arc(0,0,1,0,7); c.restore(); rgb(c,(255,246,236),.92); c.fill(); c.restore()
def maw(c,pts,tongue): # a mouth painted like hers: plum inside, soft tongue, thin brown edge
    shape(c,pts); ys=[q[1] for q in pts]; tint(c,min(ys),max(ys),[(0,(104,40,54)),(1,(150,62,72))]); c.save(); c.fill_preserve(); c.clip(); x,y,w,h=tongue; c.save(); c.translate(x,y); c.scale(w,h); c.arc(0,0,1,0,7); c.restore(); rgb(c,(214,98,96)); c.fill(); c.save(); c.translate(x-w*.3,y-h*.45); c.scale(w*.3,h*.16); c.arc(0,0,1,0,7); c.restore(); rgb(c,(240,150,140),.8); c.fill(); c.restore(); shape(c,pts); rgb(c,(84,30,42)); c.set_line_width(17); c.stroke()
def face(n,areas,lashes,fn):
    q,h=plate(areas); art=canvas(W8,H8,fn)
    for L in lashes: art=over_(art,L)
    f=art.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA); al=f[...,3:4]/255
    keep=np.maximum(cv2.GaussianBlur(dil(h.astype(np.uint8)*255,5),(5,5),0),np.clip(f[...,3]*1.6,0,255)); out[n]=small(np.dstack([np.clip(q*(1-al)+f[...,:3],0,255),keep]).astype(np.uint8)); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
fold=lambda c,*L:[line(c,9,q,(140,74,68)) for q in L]
SHUT=[bend(UN,MN,[(130,622),(320,712),(520,738),(700,690),(850,590)],-.78),bend(UF,MF,[(1195,450),(1300,520),(1420,525),(1555,440)],-.78)]
LIDS=((300,600),(440,640),(600,620),(740,540)),((1240,420),(1310,455),(1400,450),(1480,395))
def asleep(c): fold(c,*LIDS); line(c,20,[(1105,985),(1140,1015),(1185,1005),(1215,965)],(84,30,42))
def yawn(c): fold(c,*LIDS); maw(c,[(1035,985),(1050,860),(1170,775),(1262,800),(1310,900),(1250,1085),(1130,1095),(1055,1090),(1030,1050),(1035,985)],(1135,1060,105,80))
def awake(c): openeye(c,[(268,655),(300,470),(500,380),(690,385),(800,410),(850,500),(828,600),(810,690),(700,740),(560,755),(440,762),(340,745),(268,655)],600,560,184,192,618); openeye(c,[(1205,400),(1210,290),(1300,225),(1400,225),(1480,225),(1530,300),(1520,400),(1510,500),(1440,540),(1360,545),(1280,545),(1215,490),(1205,400)],1338,382,122,162,1328); line(c,14,[(300,705),(440,775),(690,775),(812,655)],(40,18,28)); line(c,13,[(1218,470),(1270,560),(1440,560),(1518,470)],(40,18,28)); [line(c,9,q,(40,18,28)) for q in ([(400,745),(385,782)],[(480,760),(478,790)],[(545,765),(552,795)],[(1465,525),(1490,545)])]
def smile(c): maw(c,[(1010,905),(1090,945),(1200,930),(1290,860),(1290,1000),(1220,1075),(1140,1070),(1060,1060),(1015,1000),(1010,905)],(1155,1060,85,60))
def hurt(c):
    for a,b,d,w in (((215,470),(745,600),(250,765),62),((1530,250),(1235,420),(1530,545),52)): # squeezed shut, thick at the corner like her lashes
        for e in (a,d): x,y=b; nx,ny=-(e[1]-y),e[0]-x; l=math.hypot(nx,ny); nx,ny=nx/l*w/2,ny/l*w/2; c.move_to(x+nx,y+ny); c.curve_to(x+(e[0]-x)*.5+nx,y+(e[1]-y)*.5+ny,x+(e[0]-x)*.8+nx*.5,y+(e[1]-y)*.8+ny*.5,*e); c.curve_to(x+(e[0]-x)*.8-nx*.7,y+(e[1]-y)*.8-ny*.7,x+(e[0]-x)*.5-nx,y+(e[1]-y)*.5-ny,x-nx,y-ny); c.close_path(); rgb(c,(30,14,24)); c.fill()
        c.arc(*b,w/2,0,7); c.fill()
    line(c,20,[(1050,1005),(1100,930),(1190,1010),(1250,920)],(84,30,42))
E1=[EN,EF]; face('FaceSleep',E1+[EM,CREASE],SHUT,asleep); face('FaceYawn',E1+[EM,CREASE],SHUT,yawn)
face('FaceAwake',E1+[CREASE],[bend(UN,MN,[(150,628),(270,532),(440,435),(620,392),(780,412),(860,455)],1),bend(UF,MF,[(1195,345),(1290,268),(1410,228),(1540,240)],1)],awake)
face('FaceSmile',E1+[EM,CREASE],[bend(UN,MN,[(180,670),(330,560),(520,508),(690,535),(820,625)],.78),bend(UF,MF,[(1200,455),(1290,372),(1410,345),(1540,390)],.78)],smile); face('FaceHurt',E1+[EM,CREASE],[],hurt)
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
