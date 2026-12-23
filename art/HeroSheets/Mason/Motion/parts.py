# Recut the Column Carver from the full-size portrait: column mallet, hat and face, coat, bag, blueprint, cuffs and boots.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/Mason.png').convert('RGBA')); F=.7
INK=(24,14,22); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
SKIN,CREAM,NAVY,PANT,LEATHER=(230,146,116),(226,200,186),(58,66,100),(104,78,82),(112,72,62)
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
MALLET=[(312,315),(325,270),(337,250),(340,235),(395,195),(450,180),(500,150),(525,134),(590,124),(612,116),(626,133),(650,130),(690,143),(714,178),(723,212),(708,252),(686,270),(682,300),(670,328),(676,352),(668,370),(625,396),(634,440),(646,470),(664,520),(680,552),(698,590),(710,640),(728,700),(752,762),(777,800),(792,815),(807,850),(800,864),(748,894),(733,886),(718,842),(706,790),(688,735),(655,660),(622,580),(605,552),(596,510),(580,482),(570,458),(545,436),(475,466),(455,452),(446,442),(414,434),(410,408),(392,388),(355,392),(320,358)]
HAND=[(660,633),(700,623),(716,640),(738,645),(750,682),(742,712),(738,724),(700,730),(692,750),(668,742),(645,717),(637,690),(645,655)]
ARM=[(520,650),(545,600),(600,585),(655,590),(660,640),(650,755),(620,768),(560,762),(520,715)]
BAG=[(388,800),(395,765),(430,728),(462,713),(500,730),(601,862),(632,858),(641,880),(655,884),(674,845),(670,820),(690,803),(714,815),(716,846),(701,890),(699,902),(691,962),(660,1032),(560,1024),(518,1010),(518,990),(533,938),(518,925),(521,908),(430,852),(393,830)]
S0=M.shape[:2]; dil=lambda m,k:cv2.dilate(m,np.ones((k,k),np.uint8)); grown=lambda pts,k:dil(pm(S0,pts),k)>0
hid=grown(MALLET,9)|grown(HAND,9)|grown(ARM,9)
def under(paint,hide): # his own pixels on top of what we paint behind the things in front of him
    p=canvas(1440,1440,paint); a=(M[...,3:4]/255.)*(~hide)[...,None]; pa=p[...,3:4]/255.; al=a+pa*(1-a); return np.dstack([(M[...,:3]*a+p[...,:3]*pa*(1-a))/np.maximum(al,1e-4),al*255]).clip(0,255).astype(np.uint8)
# --- the column: the wrapped handle runs on under the glove
A=M.copy(); m=grown(HAND,11); ys,xs=np.where(m); ok=(ys+128<1440); src=M[np.minimum(ys+128,1439),np.minimum(xs+37,1439)]; A[ys,xs]=src
cut('Mallet',MALLET,A)
cut('Fist',HAND)
# --- hat and head
def hat(c):
    poly(c,[(525,537),(548,495),(600,455),(660,425),(790,350),(790,470),(700,560),(625,552),(596,538),(560,547)],(150,98,66)); poly(c,[(600,520),(690,470),(760,480),(760,560),(630,555)],(72,46,48))
    poly(c,[(525,534),(548,495),(600,452),(640,420),(700,370),(800,300),(800,345),(700,415),(640,455),(585,500),(560,530)],(206,148,88)); poly(c,[(800,146),(735,190),(690,238),(664,300),(648,360),(638,425),(720,372),(800,300)],(196,138,82))
    poly(c,[(690,238),(664,300),(648,360),(655,360),(690,300),(730,215)],(160,106,68)); poly(c,[(652,345),(705,300),(780,262),(780,310),(700,362),(636,426)],(62,60,86)); line(c,4,[(652,345),(705,300),(780,262)]); line(c,4,[(636,426),(700,364),(800,306)]); line(c,4,[(525,537),(585,502),(640,457),(700,417)])
    poly(c,[(690,480),(740,440),(780,470),(770,540),(720,538)],(222,160,78))
HAT=[(525,536),(546,497),(590,460),(634,424),(642,370),(662,300),(690,238),(728,194),(797,148),(856,160),(886,190),(905,188),(924,206),(950,188),(990,171),(1040,180),(1082,205),(1106,240),(1102,300),(1078,358),(1056,398),(1004,392),(1005,410),(985,405),(975,428),(962,420),(956,440),(956,470),(930,500),(905,515),(860,520),(800,510),(776,494),(772,510),(782,526),(760,520),(738,532),(722,534),(708,527),(690,527),(662,556),(625,551),(596,538),(558,546)]
H=under(hat,grown(MALLET,13)); cut('Head',HAT,H)
# --- vest and shirt, then belt and coat
def vest(c): poly(c,[(690,548),(800,520),(860,640),(830,760),(806,838),(690,800)],NAVY); poly(c,[(690,556),(735,540),(790,620),(760,650),(690,640)],(226,190,172)); poly(c,[(690,640),(712,650),(720,800),(690,800)],(44,50,78)); line(c,3.4,[(690,640),(730,652),(760,650)]); poly(c,[(735,542),(765,560),(792,640),(780,710),(750,735),(758,650)],LEATHER); line(c,4,[(735,542),(770,600),(765,680),(748,738)]); poly(c,[(690,740),(752,735),(780,712),(800,700),(806,838),(690,800)],(66,74,110))
cut('Torso',[(692,562),(715,543),(745,540),(755,520),(775,503),(905,513),(925,530),(945,580),(960,640),(985,690),(1010,740),(1029,780),(1011,842),(995,830),(966,766),(925,766),(900,746),(860,746),(840,752),(808,836),(780,828),(740,818),(700,800),(694,700)],under(vest,hid))
def coat(c): poly(c,[(690,740),(1005,740),(1005,850),(690,850)],(66,46,50)); poly(c,[(690,830),(880,820),(800,1010),(690,965)],(74,66,90)); poly(c,[(690,835),(810,815),(812,848),(690,872)],LEATHER); poly(c,[(690,925),(720,920),(742,955),(690,968)],(214,148,70))
cut('Hips',[(700,760),(800,745),(1000,745),(1004,820),(1012,850),(1034,898),(1016,938),(1002,935),(1016,968),(998,985),(998,1000),(952,1022),(900,1010),(850,1002),(786,1016),(742,978),(720,958),(690,966),(694,890)],under(coat,hid|grown(BAG,7)))
cut('Bag',BAG,under(lambda c:poly(c,[(640,800),(730,800),(716,900),(650,900)],(176,112,58)),grown(MALLET,7)))
def tail(c): poly(c,[(500,1080),(700,1080),(720,740),(440,740),(400,1080)],NAVY); [line(c,2.4,q,(110,124,164)) for q in ([(470,900),(560,840)],[(600,1000),(680,900)],[(520,880),(560,1000)])]; [poly(c,q,(44,50,78)) for q in ([(560,860),(600,850),(600,1060),(570,1040)],[(640,780),(664,775),(650,1000),(630,1000)])]
cut('Tail',[(545,794),(600,770),(650,756),(700,750),(705,960),(600,1064),(557,1077),(510,1050),(522,994),(477,1056),(464,1056),(446,1010),(420,960),(440,870),(520,850)],under(tail,hid|grown(BAG,9)))
cut('ArmUp',[(985,398),(1010,394),(1075,396),(1128,432),(1106,505),(1068,548),(1075,605),(1040,621),(1010,650),(975,650),(955,640),(940,590),(918,535),(936,512),(960,503),(985,475),(1000,468),(984,452)])
cut('CuffN',[(553,1080),(580,1060),(620,1045),(700,1032),(712,1034),(787,1110),(784,1130),(725,1162),(690,1146),(650,1136),(580,1132)])
cut('CuffF',[(795,1116),(803,1078),(870,1100),(940,1095),(1008,1038),(1028,1080),(1006,1116),(966,1152),(870,1154),(820,1142)])
def boot(c): poly(c,[(585,1110),(715,1110),(715,1165),(585,1140)],(70,50,52)); poly(c,[(826,1110),(966,1110),(966,1160),(826,1160)],(70,50,52))
B=under(boot,grown([(553,1080),(712,1030),(787,1110),(725,1158),(690,1140),(580,1128)],3)|grown([(795,1116),(803,1078),(1008,1038),(1028,1080),(966,1148),(820,1138)],3))
cut('BootN',[(575,1166),(583,1130),(620,1112),(700,1116),(717,1160),(706,1192),(698,1190),(696,1240),(692,1250),(690,1295),(670,1305),(560,1307),(534,1299),(535,1268),(545,1255),(570,1215),(585,1175)],B)
cut('BootF',[(824,1180),(826,1120),(966,1118),(968,1175),(955,1180),(965,1200),(990,1215),(1030,1222),(1044,1262),(1052,1270),(1050,1295),(910,1295),(820,1287),(820,1250),(832,1248)],B)
# --- faces: paint the eyes and mouth out, then draw new ones over the same skin
X0,Y0,X1,Y1=775,375,965,500; near=[(792,412),(806,392),(836,386),(862,402),(862,416),(800,422)]; far=[(908,408),(918,398),(936,396),(948,416),(946,428),(908,420)]; mouth=[(828,440),(890,452),(920,458),(906,486),(866,482),(836,464)]
def over_(a,b): A_=b[...,3:4]/255.; al=A_+a[...,3:4]/255.*(1-A_); c=(b[...,:3]*A_+a[...,:3]*(a[...,3:4]/255.)*(1-A_))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def face(n,areas,fn):
    im=M[Y0:Y1,X0:X1].copy(); mk=np.zeros(im.shape[:2],np.uint8)
    for a in areas: cv2.fillPoly(mk,[np.array(a)-np.array([X0,Y0])],255)
    im[...,:3]=cv2.inpaint(im[...,:3].copy(),dil(mk,5),5,cv2.INPAINT_TELEA); im[...,3]=cv2.GaussianBlur(dil(mk,5),(5,5),0); o=over_(im,canvas(X1-X0,Y1-Y0,lambda c:(c.translate(-X0,-Y0),fn(c)))); out[n]=small(o); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
def eye(c,x,y,w,h):
    c.save(); c.translate(x,y); c.rotate(.12); c.scale(w,h); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(74,44,34)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
    c.save(); c.translate(x+1,y+h*.35); c.scale(w*.6,h*.45); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(176,108,58)); c.fill(); c.arc(x-w*.3,y-h*.42,w*.34,0,2*math.pi); rgb(c,(255,255,255)); c.fill()
def looking(c): eye(c,832,406,12,19); eye(c,929,414,9,17); line(c,6,[(810,394),(822,382),(842,382),(855,396)]); line(c,5.5,[(914,402),(922,393),(936,394),(944,406)])
def bared(c): c.move_to(832,444); c.curve_to(860,452,890,456,914,461); c.curve_to(908,494,850,494,832,444); c.close_path(); rgb(c,(118,38,40)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(838,449),(908,462),(902,470),(844,458)],(255,246,236))
def fierce(c): looking(c); line(c,7.5,[(800,378),(856,396)]); line(c,7,[(908,402),(946,390)]); bared(c)
def winced(c): line(c,6.5,[(804,392),(854,407),(806,420)]); line(c,6,[(946,402),(912,414),(944,426)]); poly(c,[(838,452),(906,462),(900,480),(846,472)],(255,246,236),4); line(c,2.6,[(842,463),(902,472)])
face('FaceOpen',[near,far],looking); face('FaceShout',[near,far,mouth],fierce); face('FaceHurt',[near,far,mouth],winced)
# --- drawn pieces
def sleeve(c): # upper arm in the rolled shirt
    c.new_path(); c.arc(42,42,36,math.pi,0); c.curve_to(82,70,80,90,76,106); c.line_to(8,106); c.curve_to(4,90,2,70,6,42); c.close_path(); rgb(c,(232,200,182)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(10,54),(24,44),(26,104),(11,104)],(200,162,148)); line(c,2.4,[(42,34),(37,62),(43,82),(39,102)],(120,84,82)); line(c,2.4,[(60,54),(56,86)],(120,84,82))
    c.new_path(); c.arc(14,116,11,math.pi/2,math.pi*1.5); c.arc(70,116,11,-math.pi/2,math.pi/2); c.close_path(); rgb(c,(240,212,194)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); line(c,2.2,[(26,108),(29,124)],(120,84,82)); line(c,2.2,[(56,108),(53,124)],(120,84,82))
out['Sleeve']=small(canvas(84,134,sleeve))
def fore(c):
    c.new_path(); c.arc(36,36,31,math.pi,0); c.line_to(61,108); c.line_to(11,108); c.close_path(); rgb(c,SKIN); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(8,40),(20,30),(24,104),(13,104)],(204,112,94)); [(c.arc(x,y,1.7,0,7),rgb(c,(190,98,82)),c.fill()) for x,y in ((44,40),(52,52),(40,60))]
    c.rectangle(6,88,60,34); rgb(c,(88,60,60)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4.4); c.stroke(); poly(c,[(10,92),(20,92),(20,118),(10,118)],(62,42,46))
out['Fore']=small(canvas(72,126,fore))
def thigh(c): c.new_path(); c.arc(64,64,58,math.pi,0); c.line_to(122,150); c.arc(64,150,58,0,math.pi); c.close_path(); rgb(c,PANT); c.fill_preserve(); rgb(c,INK); c.set_line_width(5); c.stroke(); poly(c,[(10,70),(30,50),(36,190),(14,170)],(82,60,68)); line(c,2.8,[(84,60),(78,150)])
out['Thigh']=small(canvas(128,212,thigh))
def neck(c): c.rectangle(6,4,88,92); rgb(c,(196,108,92)); c.fill(); line(c,4.4,[(6,4),(6,96)]); line(c,4.4,[(94,4),(94,96)])
out['Neck']=small(canvas(100,100,neck))
# --- effects (white ones are tinted when drawn)
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,HB=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+24,0,255); out['fxDust%d'%i]=q
out['fxStar']=g(HB,680,800,200,200,(84,84)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(140,140)); out['fxBurst']=g(P,0,0,256,256,(120,120)); out['fxStreak']=g(BT,304,972,256,32,(130,16))
def brick(leaf): # one cut stone, lit from the top left
    def f(c):
        poly(c,[(6,10),(14,5),(104,4),(110,10),(110,54),(102,60),(10,60),(5,54)],(214,188,172),4.4); poly(c,[(9,12),(15,8),(103,7),(107,12),(100,16),(16,17)],(246,228,212)); poly(c,[(9,50),(107,50),(102,57),(11,57)],(168,138,130)); line(c,2,[(30,60),(34,50),(28,42)],(150,118,114)); line(c,2,[(84,6),(80,16),(86,22)],(170,138,130))
        if leaf:
            for a in (-60,-20,20,60): c.save(); c.translate(57,46); c.rotate(math.radians(a)); c.move_to(0,0); c.curve_to(-8,-10,-6,-22,0,-28); c.curve_to(6,-22,8,-10,0,0); rgb(c,(236,212,196)); c.fill_preserve(); rgb(c,(140,106,104)); c.set_line_width(2.2); c.stroke(); c.restore()
    return f
out['fxBrick0']=canvas(116,64,brick(0)); out['fxBrick1']=canvas(116,64,brick(1))
def chip(p,l): return canvas(40,40,lambda c:(poly(c,p,(198,168,154),3),poly(c,l,(244,224,208))))
out['fxChip0']=chip([(5,14),(18,5),(34,12),(30,32),(10,34)],[(10,15),(19,9),(29,14),(17,20)]); out['fxChip1']=chip([(6,20),(18,5),(34,20),(22,35)],[(11,19),(18,10),(26,19),(16,23)]); out['fxChip2']=chip([(4,12),(30,7),(35,25),(13,32)],[(9,14),(28,10),(29,16),(12,20)])
def sweep(c): # the wide swipe of the column
    c.move_to(14,6); c.curve_to(150,14,176,220,24,254); c.curve_to(112,190,100,70,14,6); c.close_path(); rgb(c,(255,255,255)); c.fill()
out['fxSweep']=canvas(160,260,sweep)
def crack(c):
    r=np.random.RandomState(9)
    for i in range(11): a=2*math.pi*(i+r.rand()*.6)/11; L=.55+.45*r.rand(); q=[(100+math.cos(a+1.5)*7,28+math.sin(a+1.5)*3),(100+math.cos(a+.18)*48*L,27+math.sin(a+.18)*12*L),(100+math.cos(a)*94*L,28+math.sin(a)*25*L),(100+math.cos(a+.1)*48*L,31+math.sin(a+.1)*12*L),(100-math.cos(a+1.5)*7,28-math.sin(a+1.5)*3)]; poly(c,q,(38,24,28))
out['fxCrack']=canvas(200,56,crack)
names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(120,180,150,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
