# Recut Beekeeper from the full-size portrait: wings, antennae, hat, curls, sashes and tassels, both arms, the dipper and its loose drip of honey.
# Her bees and the poison come from her approved battle sheet (Parts.png); the honey and the daisy are cut from the portrait.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/Beekeeper.png').convert('RGBA')); OLD=np.array(Image.open(ROOT+'/art/HeroSheets/Beekeeper/Parts.png').convert('RGBA')); F=.66
INK=(48,26,20); BROWN=(126,52,24); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
SKIN,GOLD,BLACK,CREAM,MAUVE,HAIR,WING,FUR=(252,222,204),(222,164,66),(62,42,36),(246,234,228),(166,136,150),(250,184,74),(220,206,214),(184,146,118)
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
STAFF=[(1050,300),(1084,278),(1140,278),(1184,304),(1196,342),(1222,372),(1222,410),(1214,430),(1220,470),(1206,498),(1186,498),(1170,494),(1160,512),(1140,530),(1120,548),(1074,552),(1064,582),(1048,596),(1000,740),(968,824),(980,846),(966,866),(920,842),(908,832),(918,808),(938,802),(980,690),(1024,566),(1020,540),(1000,516),(986,470),(982,440),(994,390),(998,345),(1040,328)]
STICK=[(1024,560),(1056,572),(966,826),(936,808)]
DRIP=[(1138,520),(1152,494),(1202,494),(1186,528),(1184,570),(1194,610),(1180,636),(1158,640),(1134,622),(1134,594),(1150,564),(1150,540)]
FINGERS=[(1002,644),(1016,637),(1034,646),(1038,664),(1031,682),(1025,696),(1014,707),(1000,702),(988,694),(985,680),(991,666),(996,656)]
FORER=[(904,716),(924,692),(932,674),(950,674),(962,692),(974,680),(970,662),(984,644),(1002,632),(1042,646),(1044,700),(1026,718),(1002,728),(985,720),(968,768),(945,774),(925,784),(905,788),(880,778),(876,764),(893,745)]
UPPERR=[(850,622),(868,626),(890,636),(908,660),(922,662),(932,668),(936,690),(915,714),(902,742),(884,768),(866,752),(850,720)]
UPPERL=[(562,664),(568,634),(600,620),(646,612),(672,640),(700,664),(702,690),(694,714),(657,728),(658,764),(638,768),(632,786),(566,780),(556,762),(592,762),(604,738),(588,734),(572,716),(540,706),(536,680),(560,676)]
FOREL=[(396,752),(440,738),(446,728),(418,706),(420,696),(440,696),(478,714),(474,700),(500,688),(520,702),(540,698),(552,712),(572,712),(590,728),(612,738),(610,760),(590,776),(560,778),(540,788),(524,794),(512,810),(484,802),(474,784),(466,802),(448,810),(438,804),(446,780),(428,808),(410,806),(424,776),(398,776)]
TORSO=[(648,598),(666,578),(690,566),(700,540),(850,540),(858,586),(860,606),(850,622),(872,636),(880,690),(874,704),(896,738),(864,746),(850,772),(832,790),(808,820),(784,798),(778,784),(750,778),(722,744),(704,726),(698,706),(692,664),(676,650),(655,632),(656,612)]
BOWTAIL=[(708,724),(740,690),(770,694),(796,690),(830,690),(862,694),(896,738),(860,744),(846,756),(812,750),(796,756),(760,756),(742,740)]
SKIRT=[(658,742),(670,730),(700,734),(722,752),(750,774),(782,780),(808,816),(832,780),(846,762),(870,762),(892,784),(920,806),(960,850),(1000,868),(1032,896),(1036,918),(1000,968),(950,1002),(902,1002),(900,960),(884,948),(882,934),(860,920),(790,934),(774,950),(760,958),(735,958),(712,946),(650,914),(636,924),(632,946),(600,948),(592,988),(560,990),(500,962),(460,922),(432,875),(438,848),(480,823),(528,806),(533,794),(560,788),(620,780),(658,768)]
SKIRTB=[(590,925),(902,925),(906,985),(890,990),(892,1012),(800,1020),(755,1018),(745,1002),(700,1012),(640,1004),(616,985),(596,976)]
TAILL=[(500,900),(590,930),(566,988),(542,1020),(530,1070),(526,1132),(500,1138),(455,1128),(453,1140),(430,1130),(400,1120),(372,1120),(358,1100),(330,1050),(324,1035),(350,988),(400,938),(450,898)]
TASSELL=[(338,1112),(352,1100),(370,1104),(382,1118),(378,1136),(360,1148),(366,1180),(394,1216),(372,1228),(388,1244),(360,1264),(340,1270),(300,1252),(272,1205),(278,1168),(308,1143),(338,1138)]
TAILR=[(930,930),(990,930),(1040,983),(1078,1035),(1074,1052),(1064,1090),(1064,1106),(1030,1114),(990,1140),(980,1106),(935,1122),(898,1114),(910,1070),(914,1030),(902,990)]
TASSELR=[(1040,1108),(1056,1098),(1074,1104),(1084,1120),(1078,1138),(1066,1142),(1100,1153),(1138,1195),(1132,1227),(1100,1252),(1060,1258),(1026,1234),(1050,1228),(1054,1216),(1028,1210),(1056,1180),(1060,1145),(1042,1136)]
THIGHL=[(632,900),(738,900),(736,945),(714,1005),(692,1042),(664,1088),(612,1066),(598,1036),(618,1000)]
SHINL=[(596,1036),(612,1058),(645,1066),(666,1084),(652,1120),(628,1165),(618,1200),(550,1200),(554,1130),(562,1100),(570,1070)]
BOOTL=[(528,1154),(560,1156),(582,1156),(606,1166),(634,1173),(630,1242),(602,1252),(608,1290),(608,1340),(500,1340),(500,1290),(513,1255),(523,1240),(506,1222),(518,1190),(516,1172)]
THIGHR=[(776,905),(884,900),(884,985),(880,1062),(862,1092),(812,1080),(804,1040),(790,990)]
SHINR=[(804,1046),(812,1072),(832,1092),(855,1086),(882,1060),(890,1090),(898,1175),(902,1200),(838,1200),(820,1130),(804,1085)]
BOOTR=[(818,1176),(870,1166),(890,1163),(927,1163),(930,1190),(943,1222),(917,1240),(937,1265),(957,1290),(962,1332),(942,1340),(890,1340),(840,1327),(836,1310),(830,1290),(836,1240),(818,1242),(826,1205)]
HEAD=[(534,304),(558,282),(578,245),(620,220),(660,210),(700,210),(735,228),(744,244),(762,238),(790,238),(802,262),(800,284),(832,290),(872,320),(897,348),(915,356),(944,340),(940,366),(906,364),(922,390),(942,430),(950,470),(940,502),(925,504),(912,498),(890,522),(880,536),(906,556),(902,580),(898,607),(874,597),(866,572),(850,585),(815,588),(790,592),(760,584),(702,572),(708,592),(688,600),(670,577),(664,560),(654,582),(646,592),(600,598),(585,592),(542,587),(546,545),(560,508),(574,490),(560,455),(540,442),(480,442),(454,420),(454,395),(468,368),(500,364),(535,366),(562,364),(568,356),(546,342),(544,325)]
LOCKL=[(604,470),(590,440),(520,438),(480,436),(440,446),(408,480),(405,510),(418,540),(448,561),(408,575),(389,600),(396,632),(430,652),(424,660),(424,677),(445,697),(470,698),(492,686),(472,676),(470,662),(500,664),(542,647),(565,615),(562,590),(548,568),(562,564),(584,546),(560,548),(560,520),(590,508)]
LOCKR=[(890,482),(935,496),(970,498),(1002,518),(1013,545),(1003,577),(970,586),(985,566),(984,550),(966,582),(946,600),(942,614),(955,622),(972,618),(970,607),(960,594),(980,594),(988,620),(972,647),(940,655),(905,643),(888,612),(898,580),(923,560),(929,540),(918,520),(885,512)]
FLOWER=[(596,410),(614,430),(628,420),(640,428),(636,446),(630,460),(636,476),(626,490),(606,488),(596,480),(584,494),(568,488),(568,474),(576,464),(556,458),(553,446),(566,434),(580,438),(576,422),(586,411)]
ANTL=[(682,328),(698,330),(702,318),(674,262),(666,240),(667,205),(678,170),(702,137),(728,115),(726,100),(705,96),(678,110),(653,138),(639,170),(638,215),(646,250),(662,290)]
ANTR=[(794,294),(810,298),(818,275),(838,247),(872,217),(916,194),(960,188),(986,184),(988,165),(972,150),(930,152),(888,168),(853,198),(828,228),(808,260)]
WINGU=[(288,288),(298,272),(340,280),(400,308),(472,350),(520,400),(600,470),(660,600),(660,650),(600,600),(520,530),(480,520),(420,516),(368,480),(328,420),(303,350)]
WINGD=[(216,502),(228,484),(300,488),(380,508),(440,530),(560,590),(670,630),(665,665),(620,700),(560,712),(480,716),(430,716),(380,702),(318,667),(268,612),(233,545)]
front=lambda *P,k=5:np.logical_or.reduce([grown(p,k) for p in P]); NONE=np.zeros(S0,bool); Q8=8
def wingcut(n,P,skip,veins):
    h=front(*ALLF,k=9)|skip; seen=((pm(S0,P)>200)&~h&(M[...,3]>250)).astype(np.float32)[...,None]; A=M[...,:3].astype(np.float32); f=np.ones_like(A)*((A*seen).sum((0,1))/seen.sum())
    for sg in (70,30,12): b=cv2.GaussianBlur(seen,(0,0),sg)[...,None]; f=np.where(b>.004,cv2.GaussianBlur(A*seen,(0,0),sg)/np.maximum(b,1e-4),f)
    im=M.copy(); g=canvas(1440,1440,lambda c:[line(c,2.6,q,(170,134,112)) for q in veins]); f=f*(1-g[...,3:4]/255.)+g[...,:3]*(g[...,3:4]/255.); m=cv2.GaussianBlur((h&(pm(S0,P)>0)).astype(np.float32),(0,0),1.5)[...,None]
    im[...,:3]=np.clip(im[...,:3]*(1-m)+f*m,0,255); im[...,3]=np.where(h&(pm(S0,P)>0),255,im[...,3]); cut(n,P,im,3)
ALLF=(HEAD,LOCKL,UPPERL,FOREL,TORSO)
wingcut('WingU',WINGU,grown([(560,420),(700,480),(700,680),(600,640),(500,560)],1),([(655,635),(560,540),(470,452),(400,395)],[(655,635),(560,570),(470,510),(400,480)]))
wingcut('WingD',WINGD,grown(WINGU,3)|grown([(560,570),(700,600),(700,720),(555,720)],1),([(660,645),(560,625),(450,585),(380,560)],[(660,650),(565,668),(470,668),(400,650)]))
r=OLD[353:353+118,731:731+91].copy(); out['WingR']=r; box['WingR']=[842.,376.,200.,259.]
cut('TailL',TAILL,under(lambda c:(poly(c,[(440,890),(600,890),(560,1000),(480,960)],MAUVE),poly(c,[(470,900),(560,930),(520,1000),(440,980)],BLACK),line(c,5,[(505,915),(470,980)],GOLD),line(c,5,[(535,925),(500,990)],GOLD)),front(SKIRT,TASSELL)),3); cut('TasselL',TASSELL,None,3)
cut('TailR',TAILR,under(lambda c:(poly(c,[(900,930),(1000,920),(1040,990),(940,1010)],MAUVE),poly(c,[(930,930),(990,930),(1010,1000),(950,1010)],BLACK),line(c,5,[(945,940),(965,1005)],GOLD),line(c,5,[(970,940),(990,1000)],GOLD)),front(SKIRT,TASSELR)),3); cut('TasselR',TASSELR,None,3)
cut('SkirtB',SKIRTB,under(lambda c:(poly(c,SKIRTB,MAUVE),[line(c,4,[(x,930),(x+d,1006)],(134,104,120)) for x,d in ((640,-6),(690,4),(745,0),(790,6),(840,-4))]),front(SKIRT,THIGHL,THIGHR)|grown([(880,985),(905,985),(905,1020),(880,1020)],1)),3)
def thigh(P): return lambda c:(poly(c,P,(250,196,178)),)
cut('ThighL',THIGHL,under(lambda c:(poly(c,[(630,895),(740,895),(740,960),(630,960)],(246,186,170)),poly(c,[(596,1030),(690,1040),(664,1090),(606,1070)],(176,128,82))),front(SKIRT,SHINL)),3)
cut('ThighR',THIGHR,under(lambda c:(poly(c,[(774,895),(886,895),(886,960),(776,960)],(246,186,170)),poly(c,[(804,1040),(882,1050),(864,1094),(810,1084)],BLACK)),front(SKIRT,SHINR)),3)
cut('ShinL',SHINL,under(lambda c:poly(c,[(548,1140),(630,1140),(616,1204),(550,1204)],BLACK),front(BOOTL)),3); cut('ShinR',SHINR,under(lambda c:poly(c,[(824,1140),(896,1140),(902,1204),(838,1204)],BLACK),front(BOOTR)),3)
cut('BootL',BOOTL,None,3); cut('BootR',BOOTR,None,3)
def skirt(c): poly(c,[(640,730),(900,730),(960,860),(1000,880),(900,900),(660,800)],CREAM); poly(c,[(880,770),(900,770),(990,860),(960,870)],(236,222,222)); line(c,8,[(870,785),(925,828)],GOLD); poly(c,[(690,730),(880,730),(880,800),(690,800)],BLACK)
cut('Skirt',SKIRT,under(skirt,front(STAFF,TORSO,UPPERL,FORER)),3)
def chest(c): poly(c,[(640,530),(870,530),(870,625),(650,625)],FUR); [line(c,5,[(x,560+7*(x%3)),(x+12,572+7*(x%3))],(156,118,94)) for x in range(660,860,17)]; poly(c,[(700,620),(870,620),(880,760),(720,750)],CREAM); poly(c,[(740,690),(860,690),(840,780),(808,816),(760,780)],BLACK); line(c,4,[(782,700),(792,790)],GOLD); line(c,4,[(836,700),(826,786)],GOLD)
cut('Torso',TORSO,under(chest,front(HEAD,UPPERL)|front(BOWTAIL,k=7)),3)
cut('Bow',BOWTAIL,None,3)
cut('UpperL',UPPERL,under(lambda c:poly(c,[(600,620),(700,630),(700,720),(600,720)],CREAM),front(LOCKL)),3)
cut('ForeL',FOREL,under(lambda c:poly(c,[(540,714),(620,730),(612,772),(550,778)],BLACK),front(UPPERL)),3)
cut('UpperR',UPPERR,under(lambda c:poly(c,UPPERR,(238,224,222)),front(TORSO,FORER)),3)
def glove(c): poly(c,[(960,690),(1000,640),(1036,650),(1040,700),(1004,724),(960,740)],BLACK); poly(c,[(930,700),(962,700),(966,760),(940,766)],CREAM); poly(c,[(886,738),(930,720),(930,780),(886,776)],BLACK)
cut('ForeR',FORER,under(glove,front(STICK,k=9)|front(FINGERS)|front(UPPERR,k=3)),3)
def stick(c): line(c,42,[(1036,580),(952,812)],INK); line(c,34,[(1036,580),(952,812)],(84,54,44)); line(c,7,[(1034,582),(950,808)],(150,104,84))
cut('Staff',STAFF,under(stick,front(FINGERS)|grown([(1000,630),(1044,640),(1044,724),(985,728),(970,700)],1)),3)
cut('Drip',DRIP,under(lambda c:poly(c,[(1140,490),(1202,490),(1186,530),(1150,530)],(250,160,30)),front(STAFF,k=3)),3)
cut('Fingers',FINGERS,None,3)
# the head with the antennae lifted off, and holes cut where the wings show through
H=M.copy(); H[...,:3]=cv2.inpaint(M[...,:3].copy(),(grown(ANTL,9)&grown([(640,205),(745,205),(745,340),(640,340)],1)).astype(np.uint8)*255,7,cv2.INPAINT_TELEA); q=grown([(630,214),(700,212),(700,330),(660,330)],1); H[...,3]=np.where(grown(ANTL,5)&(np.mgrid[0:1440,0:1440][0]<215),0,np.where(q&grown(ANTL,9),255,H[...,3]))
H[grown([(478,402),(490,386),(514,392),(520,401),(508,410),(504,422),(488,416),(477,420)],1),3]=0
def scalp(c): poly(c,[(545,400),(650,400),(650,500),(545,500)],(214,140,48)); poly(c,[(560,440),(660,440),(660,560),(560,560)],BLACK); poly(c,[(780,240),(812,270),(812,300),(790,300)],HAIR)
cut('Head',HEAD,under(scalp,front(LOCKL,k=3)|grown(FLOWER,5),H),3)
K=M.copy(); K[grown([(517,536),(530,526),(550,522),(558,526),(545,546),(528,545)],1),3]=0; K[grown([(458,612),(468,603),(496,602),(498,609),(480,619),(460,620)],1),3]=0
cut('LockL',LOCKL,under(lambda c:poly(c,[(540,440),(604,440),(604,508),(540,508)],(236,150,54)),grown(FLOWER,5),K),3)
cut('LockR',LOCKR,under(lambda c:poly(c,[(884,480),(950,490),(940,530),(884,514)],(226,146,56)),front(HEAD)),3)
cut('AntL',ANTL,None,3); cut('AntR',ANTR,None,3); cut('fxDaisy',FLOWER,None,2.6)
# --- faces: her own painted lashes, bent into each expression over skin filled in behind them (portrait pixels x8 from X0,Y0)
X0,Y0,X1,Y1=660,430,900,600; Q=8; W8,H8=(X1-X0)*Q,(Y1-Y0)*Q
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def m1(pts): return cv2.resize(cv2.fillPoly(np.zeros((H8,W8),np.uint8),[np.array(pts,np.int32)],255),(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA)>8
P1=M[Y0:Y1,X0:X1,:3].astype(np.float32); BIG=cv2.resize(M[Y0:Y1,X0:X1,:3],(W8,H8),interpolation=cv2.INTER_CUBIC)
LN=[(60,396),(190,350),(225,240),(400,150),(560,165),(780,200),(880,330),(860,395),(800,310),(690,272),(600,258),(480,270),(330,328),(265,440),(310,570),(200,460)]; LF=[(1280,475),(1320,400),(1400,330),(1480,312),(1615,300),(1645,360),(1715,400),(1705,520),(1755,558),(1665,615),(1570,690),(1612,590),(1605,500),(1560,425),(1490,388),(1400,388),(1330,430)]
EN=[(55,400),(190,335),(220,230),(400,135),(560,150),(790,190),(895,330),(865,410),(835,470),(790,640),(700,705),(520,700),(400,670),(300,590),(200,470)]; EF=[(1270,480),(1310,390),(1400,322),(1480,302),(1625,292),(1655,355),(1725,395),(1715,520),(1765,560),(1670,625),(1590,740),(1500,785),(1400,785),(1290,730),(1255,620)]; EM=[(780,900),(830,790),(950,785),(1130,810),(1215,860),(1190,990),(1120,1100),(980,1145),(860,1110),(790,1010)]
CREASE=[(430,120),(620,85),(760,120),(870,235),(840,250),(740,170),(600,140),(440,160)]
CN=[(335,190),(190,345),(212,480),(340,690)]; CF=[(1560,280),(1650,390),(1722,470),(1592,760)]
def fill(img,hole,side): # smooth colour in from around the hole, never across the edge of the face
    r=img.copy(); k=~hole; [r.__setitem__((hole&s),img[(cv2.dilate((hole&s).astype(np.uint8),np.ones((9,9)))>0)&k&s&(img.sum(2)>430)].mean(0)) for s in side]
    for _ in range(1500):
        n=np.zeros_like(r); w=np.zeros(r.shape[:2]+(1,),np.float32)
        for s in side:
            s1=s.astype(np.float32)[...,None]*(((img.sum(2)>430))|hole)[...,None]; a=sum(np.roll(r*s1,d,x) for x in(0,1) for d in(1,-1)); b=sum(np.roll(s1,d,x) for x in(0,1) for d in(1,-1)); h=(hole&s)[...,None]; n+=np.where(h,a,0); w+=np.where(h,b,0)
        r=np.where(w>0,n/np.maximum(w,1),r)
    return r
FACE=m1(CN+[(300,820),(330,1010),(560,1090),(960,1200),(1500,1060),(1590,900)]+CF[::-1]+[(1440,60),(1380,300),(1100,240),(860,0),(470,0)])
def plate(areas):
    h=np.zeros(P1.shape[:2],bool)
    for a in areas: h|=m1(a)
    h=dil(h.astype(np.uint8),3)>0; q=fill(P1,h,(FACE,~FACE)); e=canvas(W8,H8,lambda c:(line(c,15,CN),line(c,15,CF))); e=cv2.resize(e,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA); a=e[...,3:4]/255.*h[...,None]; return q*(1-a)+np.array(BROWN)*a,h
def lash(pts): m=cv2.fillPoly(np.zeros((H8,W8),np.uint8),[np.array(pts,np.int32)],255); L=BIG.astype(np.float32).mean(2); return np.dstack([BIG,(np.clip((104-L)/40,0,1)*cv2.GaussianBlur(m,(5,5),0)).astype(np.uint8)])
UN,UF=lash(LN),lash(LF); yy,xx=np.mgrid[0:H8,0:W8].astype(np.float32)
MN=lambda x:610-(x-200)*.328; MF=lambda x:345-(x-1200)*.26 # middle of each painted lash
def bend(L,mid,at,s): # move the painted lash so its middle runs through the points in `at`
    p=np.array(at,float); f=np.polyfit(p[:,0],p[:,1],min(len(p)-1,3)); x=np.clip(xx,p[0,0],p[-1,0]); t=np.polyval(f,x)+np.where(xx>p[-1,0],np.polyval(np.polyder(f),p[-1,0])*(xx-p[-1,0])*.35,np.polyval(np.polyder(f),p[0,0])*(xx-p[0,0])*.35*(xx<p[0,0])); return cv2.remap(L,xx,(mid(xx)+(yy-t)/s).astype(np.float32),cv2.INTER_LINEAR,borderValue=(40,20,18,0))
def shape(c,pts): c.move_to(*pts[0]); [c.curve_to(*pts[i],*pts[i+1],*pts[i+2]) for i in range(1,len(pts),3)]; c.close_path()
def tint(c,y0,y1,cols):
    g=cairo.LinearGradient(0,y0,0,y1); [g.add_color_stop_rgba(p,q[0]/255,q[1]/255,q[2]/255,1) for p,q in cols]; c.set_source(g)
def maw(c,pts,tongue): # a mouth painted like hers: plum inside, soft tongue, thin brown edge
    shape(c,pts); ys=[q[1] for q in pts]; tint(c,min(ys),max(ys),[(0,(104,40,54)),(1,(150,62,72))]); c.save(); c.fill_preserve(); c.clip(); x,y,w,h=tongue; c.save(); c.translate(x,y); c.scale(w,h); c.arc(0,0,1,0,7); c.restore(); rgb(c,(214,98,96)); c.fill(); c.save(); c.translate(x-w*.3,y-h*.45); c.scale(w*.3,h*.16); c.arc(0,0,1,0,7); c.restore(); rgb(c,(240,150,140),.8); c.fill(); c.restore(); shape(c,pts); rgb(c,(84,30,42)); c.set_line_width(17); c.stroke()
def face(n,areas,lashes,fn):
    q,h=plate(areas); art=canvas(W8,H8,fn)
    for L in lashes: art=over_(art,L)
    f=art.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA); al=f[...,3:4]/255
    keep=np.maximum(cv2.GaussianBlur(dil(h.astype(np.uint8)*255,5),(5,5),0),np.clip(f[...,3]*1.6,0,255)); out[n]=small(np.dstack([np.clip(q*(1-al)+f[...,:3],0,255),keep]).astype(np.uint8)); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
UN,UF=lash(LN),lash(LF); yy,xx=np.mgrid[0:H8,0:W8].astype(np.float32); fN=np.polyfit([110,230,340,480,600,720,830],[400,345,285,232,220,245,330],3); fF=np.polyfit([1300,1370,1480,1580,1660,1720],[440,368,345,372,450,540],3); MN=lambda x:np.polyval(fN,np.clip(x,90,850)); MF=lambda x:np.polyval(fF,np.clip(x,1290,1730))
fold=lambda c,*L:[line(c,8,q,(232,150,134)) for q in L]
def blush(c): [line(c,6,q,(244,166,150)) for q in ([(490,720),(520,790)],[(540,720),(575,795)],[(600,715),(640,785)],[(1380,830),(1410,890)],[(1430,825),(1470,900)])]
SHUT=[bend(UN,MN,[(170,480),(330,600),(520,650),(700,630),(840,540)],-.8),bend(UF,MF,[(1290,620),(1380,705),(1500,715),(1690,600)],-.8)]
def rest(c): blush(c); fold(c,[(330,470),(480,520),(620,505),(760,430)],[(1330,560),(1420,600),(1510,590),(1600,520)]); line(c,17,[(900,900),(950,965),(1060,960),(1100,880)],(150,60,40))
E1=[EN,EF]; face('FaceShut',E1+[EM,CREASE],SHUT,rest)
face('FaceHappy',E1+[CREASE],[bend(UN,MN,[(190,600),(340,465),(530,405),(700,440),(840,570)],.8),bend(UF,MF,[(1290,640),(1390,525),(1490,500),(1690,610)],.8)],blush)
# lids half down over her own eyes: brave (slanting in) or tired (slanting out)
OV=lambda t,u:[[(55,400),(190,335),(220,230),(400,135),(560,150),(790,190),(895,330)]+t[::-1],[(1270,480),(1310,390),(1400,322),(1480,302),(1625,292),(1655,355),(1725,395)]+u[::-1]]
bn=[(130,330),(330,300),(540,320),(720,385),(850,470)]; bf=[(1285,560),(1390,470),(1500,425),(1610,410),(1720,450)]
def brave(c): line(c,24,[(400,90),(560,110),(700,160),(800,240)],(140,72,30)); line(c,22,[(1330,330),(1420,250),(1500,215),(1570,205)],(140,72,30)); line(c,17,[(880,930),(960,900),(1060,900),(1130,925)],(150,60,40))
face('FaceBrave',OV(bn,bf)+[EM,CREASE],[bend(UN,MN,bn,.9),bend(UF,MF,bf,.9)],brave)
tn=[(140,450),(320,380),(520,350),(700,360),(850,420)]; tf=[(1290,500),(1390,440),(1500,430),(1610,470),(1720,550)]
face('FaceTired',OV(tn,tf)+[EM,CREASE],[bend(UN,MN,tn,.9),bend(UF,MF,tf,.9)],lambda c:(fold(c,[(330,260),(480,225),(620,225),(760,270)],[(1390,350),(1480,330),(1550,350),(1620,390)]),line(c,17,[(890,960),(940,900),(1040,980),(1110,910)],(150,60,40))))
def hurt(c):
    blush(c)
    for a,b,d,w in (((230,300),(760,470),(260,640),58),((1690,420),(1330,570),(1680,730),50)):
        for e in (a,d): x,y=b; nx,ny=-(e[1]-y),e[0]-x; l=math.hypot(nx,ny); nx,ny=nx/l*w/2,ny/l*w/2; c.move_to(x+nx,y+ny); c.curve_to(x+(e[0]-x)*.5+nx,y+(e[1]-y)*.5+ny,x+(e[0]-x)*.8+nx*.5,y+(e[1]-y)*.8+ny*.5,*e); c.curve_to(x+(e[0]-x)*.8-nx*.7,y+(e[1]-y)*.8-ny*.7,x+(e[0]-x)*.5-nx,y+(e[1]-y)*.5-ny,x-nx,y-ny); c.close_path(); rgb(c,(44,20,18)); c.fill()
        c.arc(*b,w/2,0,7); c.fill()
    maw(c,[(850,1010),(860,890),(980,850),(1070,860),(1150,880),(1170,980),(1130,1030),(1050,1000),(930,1010),(850,1010)],(1000,1000,110,60))
face('FaceHurt',E1+[EM,CREASE],[],hurt)
# --- effects: her own bees, honey, daisies and poison
def old(n,x,y,w,h,k): out[n]=small(OLD[y:y+h,x:x+w].copy(),(round(w*k),round(h*k)))
old('fxBee0',3,598,153,127,.78); old('fxBee1',321,341,153,127,.78); old('fxSwirl',3,3,272,204,.66); old('fxFlash',3,465,153,127,.7)
pz=OLD[640:718,286:336].copy(); pz[...,3]=np.minimum(pz[...,3],pm(pz.shape,[(25,2),(32,15),(45,42),(43,62),(25,75),(8,63),(5,44),(17,17)])); out['fxPoison']=small(pz,(50,78))
cut('fxDrop',[(1156,540),(1182,545),(1186,580),(1194,612),(1180,638),(1156,640),(1134,622),(1134,594),(1150,568)],None,2.6)
cut('fxBlob',[(1050,334),(1056,303),(1084,284),(1130,284),(1174,303),(1190,330),(1190,354),(1150,346),(1100,332)],None,2.6)
def comb(): # one cell of honeycomb, filled with the painted honey
    P=[(60+54*math.cos(math.pi/6+k*math.pi/3),60+54*math.sin(math.pi/6+k*math.pi/3)) for k in range(6)]; I_=[(60+40*math.cos(math.pi/6+k*math.pi/3),60+40*math.sin(math.pi/6+k*math.pi/3)) for k in range(6)]
    wax=canvas(120,120,lambda c:(poly(c,P,(236,176,74),5),poly(c,[P[3],P[4],P[5],I_[5],I_[4],I_[3]],(255,220,136)),poly(c,[P[0],P[1],P[2],I_[2],I_[1],I_[0]],(196,126,52)))); tex=cv2.resize(M[296:344,1080:1170,:3],(120,120),interpolation=cv2.INTER_CUBIC); im=over_(wax,np.dstack([tex,pm((120,120),I_)])); return over_(im,canvas(120,120,lambda c:(c.move_to(*I_[-1]),[c.line_to(*q) for q in I_],rgb(c,INK),c.set_line_width(4),c.stroke())))
out['fxComb']=small(comb())
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+40,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(140,140)); out['fxBurst']=g(P,0,0,256,256,(120,120)); out['fxStreak']=g(BT,304,972,256,32,(130,16))

names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
