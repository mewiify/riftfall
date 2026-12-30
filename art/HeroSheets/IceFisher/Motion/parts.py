# Recut Moon Hook from the full-size portrait: hood and its two plumes, cloak, tail, arm, rod, line, ice hook and the little fish.
# Every effect is cut from the same painting, so the ice, snow and fish always match.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/IceFisher.png').convert('RGBA')); F=.68
INK=(26,24,48); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
NAVY,DUSK,LILAC,SNOW,PLUM,WOOD=(44,50,98),(112,122,178),(186,188,224),(243,236,246),(58,50,80),(96,66,56)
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
HOOD=[(486,470),(484,400),(500,345),(556,318),(572,270),(622,250),(642,205),(700,168),(716,132),(752,108),(812,114),(862,142),(876,170),(916,192),(938,250),(970,282),(980,325),(962,368),(970,410),(950,458),(962,488),(940,512),(908,540),(870,540),(838,522),(832,542),(800,534),(772,512),(728,506),(690,512),(640,520),(588,518),(536,512),(504,496)]
ARM=[(690,600),(712,572),(746,560),(768,544),(812,538),(850,548),(865,566),(862,584),(884,590),(897,622),(892,646),(866,662),(838,668),(818,652),(800,650),(788,672),(782,704),(764,718),(740,712),(720,704),(718,684),(696,672),(686,640)]
ROD=[(716,742),(744,722),(780,686),(840,630),(888,588),(906,560),(950,512),(966,500),(964,462),(984,424),(1024,408),(1064,426),(1084,466),(1074,508),(1044,532),(1006,540),(984,548),(962,546),(908,606),(850,654),(792,702),(764,738),(736,760)]
ROPE=[(988,498),(998,474),(1020,470),(1036,488),(1034,520),(1040,546),(1032,560),(1038,574),(1032,590),(1030,638),(1040,652),(1034,668),(1030,676),(998,676),(992,664),(986,652),(998,636),(1000,592),(992,574),(1000,558),(990,528)]
HOOK=[(966,706),(984,688),(992,664),(1034,664),(1042,688),(1059,704),(1056,738),(1040,750),(1044,776),(1100,812),(1142,880),(1164,960),(1158,1060),(1112,1152),(1040,1208),(960,1222),(880,1202),(818,1138),(798,1060),(818,978),(868,912),(934,884),(904,928),(870,982),(864,1032),(900,1084),(960,1096),(1014,1074),(1054,1018),(1062,940),(1044,880),(1016,834),(998,836),(976,838),(966,816),(938,790),(966,772),(978,770),(984,748),(968,738)]
FISH=[(968,868),(972,850),(988,842),(1000,850),(1002,870),(996,888),(1010,914),(1014,946),(1030,948),(1028,990),(1012,994),(996,1016),(1004,1050),(978,1042),(950,1054),(964,1012),(948,990),(934,988),(934,948),(950,946),(956,914),(974,890)]
BROOCH=[(422,560),(436,540),(480,528),(548,540),(610,552),(628,528),(664,514),(700,530),(708,544),(776,536),(778,546),(706,560),(692,584),(664,594),(640,586),(622,570),(596,582),(560,586),(500,576),(470,556),(440,556),(438,572)]
TASSEL=[(646,592),(668,592),(668,626),(676,660),(670,704),(640,720),(606,706),(594,676),(604,646),(640,626)]
BELL=[(820,664),(846,664),(848,682),(860,712),(856,742),(828,754),(802,742),(796,712),(816,684)]
PANEL=[(700,690),(738,706),(724,744),(704,800),(688,870),(674,948),(650,922),(614,872),(570,846),(524,850),(506,880),(536,866),(544,880),(520,898),(488,896),(490,870),(508,838),(540,800),(580,740),(640,700)]
PLUME_A=[(740,112),(700,68),(640,60),(560,82),(500,128),(478,152),(438,146),(426,164),(446,184),(474,186),(404,206),(336,240),(304,290),(312,326),(342,338),(354,322),(336,306),(362,284),(420,274),(428,300),(456,326),(500,326),(540,360),(640,340),(760,240),(790,160)]
PLUME_B=[(424,296),(416,320),(392,340),(346,376),(332,424),(350,456),(374,466),(382,450),(366,430),(384,412),(418,404),(420,440),(446,480),(490,504),(560,500),(640,420),(600,330),(500,320),(456,326)]
TAIL=[(540,950),(600,950),(650,985),(684,1040),(670,1100),(630,1124),(594,1140),(588,1160),(604,1184),(592,1196),(548,1172),(536,1156),(508,1130),(502,1100),(520,1080),(546,1076),(550,1050),(536,1030)]
TIP=[(584,1178),(604,1180),(636,1192),(650,1226),(638,1250),(612,1250),(594,1230),(592,1204)]
LOWER=[(340,800),(396,770),(450,742),(540,700),(612,684),(640,690),(690,700),(730,720),(742,770),(724,830),(716,880),(736,912),(786,930),(778,980),(740,988),(700,996),(678,1022),(640,1004),(600,1016),(540,1036),(480,1034),(440,1040),(396,1020),(382,976),(330,960),(306,910),(316,850)]
TORSO=[(530,520),(600,500),(700,490),(860,520),(890,560),(915,600),(940,650),(946,690),(930,740),(914,762),(912,820),(890,880),(840,920),(792,936),(778,972),(720,984),(650,950),(640,840),(620,790),(560,760),(430,790),(362,810),(350,770),(360,740),(300,775),(276,745),(286,706),(308,700),(310,740),(350,728),(352,690),(372,640),(420,604),(480,588),(500,560)]
# hood: the face and hair stay with it; the fur goes on under the plumes
cut('Hood',HOOD,under(lambda c:poly(c,[(520,480),(700,500),(940,500),(900,300),(600,300)],DUSK),np.zeros(S0,bool)))
front=lambda *P,k=7:np.logical_or.reduce([grown(p,k) for p in P])
cut('PlumeA',PLUME_A,under(lambda c:(poly(c,[(480,360),(560,200),(740,100),(820,150),(700,360)],LILAC),poly(c,[(520,350),(640,260),(700,300),(620,360)],DUSK)),front(HOOD)))
cut('PlumeB',PLUME_B,under(lambda c:(poly(c,[(400,290),(660,300),(660,510),(440,510)],LILAC),poly(c,[(470,400),(640,380),(640,510),(500,510)],DUSK)),front(HOOD)|grown([(420,270),(470,330),(520,326),(560,300),(480,240)],3)))
def robe(c): poly(c,[(360,560),(560,480),(900,480),(960,700),(900,900),(740,940),(560,820),(340,800)],PLUM); poly(c,[(520,490),(900,490),(900,560),(560,560)],(48,42,70)); poly(c,[(780,640),(930,620),(915,780),(840,880),(780,800)],(92,102,160)); poly(c,[(690,560),(790,560),(780,760),(700,780)],(46,42,72)); poly(c,[(600,770),(720,780),(800,900),(790,1000),(640,1000)],(120,128,184))
cut('Torso',TORSO,under(robe,front(HOOD,ARM,ROD,TASSEL,BELL)|front(BROOCH,k=13)|grown(PANEL,5)|grown(LOWER,5)))
def skirt(c): poly(c,[(400,790),(640,690),(760,700),(760,960),(700,1030),(480,1010),(400,900)],(62,66,116)); poly(c,[(560,860),(690,840),(690,960),(620,960)],NAVY)
cut('Lower',LOWER,under(skirt,front(ARM,ROD,TASSEL)|grown(PANEL,7)))
cut('Panel',PANEL,under(lambda c:poly(c,[(560,760),(660,660),(760,660),(740,740),(700,840),(600,850)],PLUM),front(ARM,ROD,TASSEL)|grown([(600,690),(560,740),(520,800),(480,820),(480,680)],1)))
cut('Tail',TAIL,under(lambda c:poly(c,[(530,940),(620,940),(600,1010),(545,1030)],LILAC),grown([(480,955),(560,955),(545,1040),(480,1036)],3)),3)
cut('Tip',TIP,None,3)
cut('Arm',ARM,under(lambda c:poly(c,[(680,560),(760,540),(760,700),(690,680)],PLUM),grown(BROOCH,5)))
def stick(c): line(c,40,[(728,748),(975,522)],INK); line(c,32,[(728,748),(975,522)],WOOD); line(c,8,[(735,734),(970,518)],(150,106,82)); c.arc(1024,470,40,0,2*math.pi); rgb(c,(84,70,80)); c.set_line_width(34); c.stroke()
N=M.copy(); hole=np.hypot(np.mgrid[0:1440,0:1440][1]-1023,np.mgrid[0:1440,0:1440][0]-468)<24; N[hole&(M[...,:3].min(2)>150),3]=0
cut('Rod',ROD,under(stick,front(ARM,ROPE,k=5),N)); q=out['Rod']; 
cut('Rope',ROPE,None,3)
cut('Brooch',BROOCH,under(lambda c:None,np.zeros(S0,bool)),3); cut('Tassel',TASSEL,None,3); cut('Bell',BELL,None,3)
cut('fxHook',HOOK,None,3); F_=F; F=1.15; cut('fxFish',FISH,None,3); F=F_ # the fish is kept larger, for the big catch
cut('fxDrop0',[(380,1070),(440,1068),(456,1110),(452,1150),(400,1150),(378,1110)],None,2.6); cut('fxDrop1',[(314,526),(370,524),(380,552),(372,578),(330,578),(314,556)],None,2.6); cut('fxDrop2',[(486,1178),(520,1178),(532,1200),(526,1222),(498,1220),(484,1200)],None,2.6); cut('fxDrop3',[(730,1116),(764,1116),(768,1140),(756,1158),(730,1152)],None,2.6)
# --- faces: two white lights in the dark of the hood. Same lights, new shapes.
X0,Y0,X1,Y1=736,352,884,434; Q=4
DARKFACE=dil((cv2.GaussianBlur(M[Y0:Y1,X0:X1,:3],(0,0),1).max(2)<150).astype(np.uint8),1); EYES=np.zeros((Y1-Y0,X1-X0),np.uint8); [cv2.ellipse(EYES,(cx-X0,cy-Y0),(rx,ry),0,0,360,255,-1) for cx,cy,rx,ry in ((770,393,26,29),(857,396,18,27))]
PLAIN=cv2.inpaint(M[Y0:Y1,X0:X1,:3].copy(),np.maximum(EYES,(DARKFACE==0).astype(np.uint8)*255),7,cv2.INPAINT_TELEA); PLAIN=cv2.GaussianBlur(PLAIN,(0,0),1.6).astype(np.float32)
AREA=np.zeros_like(EYES); [cv2.ellipse(AREA,(cx-X0,cy-Y0),(rx,ry),0,0,360,255,-1) for cx,cy,rx,ry in ((770,393,33,36),(857,396,25,34))]; AREA=cv2.GaussianBlur(np.where((DARKFACE>0)|(EYES>0),AREA,0).astype(np.uint8),(5,5),0)
def face(n,fn):
    a=canvas((X1-X0)*Q,(Y1-Y0)*Q,lambda c:(c.scale(Q,Q),c.translate(-X0,-Y0),fn(c))).astype(np.float32); a[...,:3]*=a[...,3:4]/255; a=cv2.resize(a,(X1-X0,Y1-Y0),interpolation=cv2.INTER_AREA); g=cv2.GaussianBlur(a[...,3],(0,0),5)[...,None]/255*.4
    al=a[...,3:4]/255; im=np.clip((PLAIN*(1-g)+np.array((112,130,220))*g)*(1-al)+a[...,:3],0,255); out[n]=small(np.dstack([im,AREA]).astype(np.uint8)); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
W_=(250,248,252)
def eye(c,x,y,rx,ry,r=0): c.save(); c.translate(x,y); c.rotate(r); c.scale(rx,ry); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,W_); c.fill()
def lid(c,x,y,w,h,t,s): # a crescent: s>0 smiles up, s<0 rests shut
    c.move_to(x-w,y); c.curve_to(x-w*.6,y-h*s,x+w*.6,y-h*s,x+w,y); c.curve_to(x+w*.55,y-(h-t)*s,x-w*.55,y-(h-t)*s,x-w,y); c.close_path(); rgb(c,W_); c.fill_preserve(); c.set_source_rgba(.98,.97,.99,1); c.set_line_width(2.4); c.stroke()
face('FaceShut',lambda c:(lid(c,770,396,20,17,10,-1),lid(c,857,399,14,16,10,-1)))
face('FaceHappy',lambda c:(lid(c,770,404,21,30,11,1),lid(c,857,406,14.5,28,11,1)))
face('FaceWide',lambda c:(eye(c,770,392,25,29),eye(c,857,395,17,27)))
def sly(c): c.save(); c.rectangle(730,392,160,60); c.clip(); eye(c,770,393,20,24); eye(c,857,396,13,22); c.restore(); line(c,4,[(749,392),(791,392)],W_); line(c,4,[(844,392),(870,392)],W_)
face('FaceSly',sly)
def hurt(c):
    for P in ([(752,378),(786,394),(752,411)],[(871,381),(845,396),(871,412)]): c.move_to(*P[0]); c.line_to(*P[1]); c.line_to(*P[2]); rgb(c,W_); c.set_line_width(7.5); c.stroke()
face('FaceHurt',hurt)
# the upper sleeve, seen when the arm reaches away from the shoulder: the same rune-marked cloth
def sleeve(c):
    c.new_path(); c.arc(48,48,43,math.pi,0); c.line_to(91,132); c.arc(48,132,43,0,math.pi); c.close_path(); rgb(c,(62,54,86)); c.fill_preserve(); c.save(); c.clip(); poly(c,[(0,0),(30,0),(26,190),(0,190)],(44,38,64)); poly(c,[(66,20),(96,20),(96,190),(72,190)],(82,74,112)); [line(c,5,q,(168,158,190)) for q in ([(42,58),(56,72)],[(56,58),(42,72)],[(44,104),(58,98),(50,116)])]; c.restore(); c.new_path(); c.arc(48,48,43,math.pi,0); c.line_to(91,132); c.arc(48,132,43,0,math.pi); c.close_path(); rgb(c,INK); c.set_line_width(5); c.stroke()
out['Sleeve']=small(canvas(96,180,sleeve))
# --- effects cut from the painted ice, or painted with the same colors
def shard(n,cx,cy,pts):
    p=[(cx+x,cy+y) for x,y in pts]; cut(n,[(round(x),round(y)) for x,y in p],None,2.6)
shard('fxIce0',1110,930,[(-34,-70),(-8,-88),(30,-20),(36,40),(6,92),(-18,30)]); shard('fxIce1',1000,1150,[(-62,-16),(-20,-40),(44,-30),(66,4),(20,36),(-40,30)]); shard('fxIce2',862,1096,[(-34,-30),(0,-52),(26,-4),(30,34),(0,56),(-28,22)])
cut('fxSpike',[(934,884),(904,928),(870,982),(864,1032),(876,1062),(806,1096),(798,1060),(818,978),(868,912)],None,3)
def holeart(): # a hole in the ice seen from the side: a rim of the painted ice, and water as dark as the hood
    w,h=340,120; tex=cv2.resize(np.hstack([M[1106:1188,905:1048,:3],M[1106:1188,905:1048,:3][:,::-1]]),(w,h),interpolation=cv2.INTER_CUBIC)
    P=[(8,60),(24,40),(48,34),(70,20),(104,18),(124,8),(170,13),(206,5),(238,18),(272,20),(300,36),(332,54),(326,76),(296,86),(276,100),(236,102),(210,114),(168,107),(124,115),(96,103),(56,100),(36,84),(14,78)]; W=[(42,60),(62,44),(92,40),(118,29),(170,34),(212,27),(250,38),(284,44),(300,60),(280,74),(246,78),(214,88),(166,82),(120,90),(88,78),(58,74)]
    m=pm((h,w),P); im=np.dstack([tex,m]); shade=np.clip((np.mgrid[0:h,0:w][0]-62)/50,0,1)[...,None]; im[...,:3]=(im[...,:3]*(1-.28*shade)+np.array((96,112,180))*.28*shade).astype(np.uint8)
    y,x=np.mgrid[0:h,0:w].astype(np.float32); d=np.clip(((x-170)/132)**2+((y-62)/30)**2,0,1)[...,None]; sea=np.dstack([(np.array((78,92,160))*(1-d)+np.array((30,32,66))*d),pm((h,w),W)]).astype(np.uint8); im=over_(im,sea)
    k=canvas(w,h,lambda c:([(c.move_to(*L[-1]),[c.line_to(*q) for q in L],rgb(c,INK),c.set_line_width(t),c.stroke()) for L,t in ((P,5),(W,4))],[line(c,3,q,(176,192,238)) for q in ([(96,58),(116,54),(134,55),(150,58)],[(190,70),(208,66),(226,67),(240,70)],[(176,48),(188,46),(200,46),(210,48)])],[line(c,2.6,q,(104,116,182)) for q in ([(48,36),(66,45)],[(270,22),(256,38)],[(322,76),(290,68)],[(58,98),(76,78)],[(124,10),(124,28)],[(208,112),(206,88)])])); return over_(im,k)
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
out['fxHole']=small(holeart())
def rope(c): line(c,15,[(8,9),(88,9)],INK); line(c,9,[(8,9),(88,9)],(206,148,84)); [line(c,2.6,[(x,14),(x+7,4)],(134,88,48)) for x in range(12,86,11)]
out['fxLine']=small(canvas(96,18,rope))
def flake(c):
    c.translate(40,40)
    for k in range(6): c.save(); c.rotate(k*math.pi/3); line(c,6,[(0,0),(0,-32)],(255,255,255)); line(c,5,[(-10,-28),(0,-17),(10,-28)],(255,255,255)); c.restore()
out['fxFlake']=small(canvas(80,80,flake))
def slash(c): c.move_to(10,20); c.curve_to(120,-10,230,60,236,196); c.curve_to(196,100,110,46,10,20); c.close_path(); rgb(c,(255,255,255)); c.fill()
out['fxMoon']=small(canvas(246,206,slash))
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+62,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(140,140)); out['fxBurst']=g(P,0,0,256,256,(120,120)); out['fxStreak']=g(BT,304,972,256,32,(130,16))

names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
