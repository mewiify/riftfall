# Recut the Slingshot Skater from the full-size portrait: separate hair, cape, bag, sling, skates and faces.
import json, math, os, sys, zipfile, io, numpy as np, cv2, cairocffi as cairo, rectpack
from PIL import Image
ROOT=os.environ.get('RIFTFALL') or os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..'))
M=np.array(Image.open(ROOT+'/art/UnitPortraits/Skater.png').convert('RGBA')); F=.6
INK=(24,14,22); rgb=lambda c,t,a=1:c.set_source_rgba(t[0]/255,t[1]/255,t[2]/255,a)
TEAL,IVORY,NAVY=(56,82,94),(236,204,176),(62,55,78)
out={}; box={}
def pm(shape,pts,off=(0,0)):
    m=np.zeros((shape[0]*2,shape[1]*2),np.uint8); cv2.fillPoly(m,[np.round((np.array(pts)-np.array(off))*2).astype(np.int32)],255); return cv2.resize(m,(shape[1],shape[0]),interpolation=cv2.INTER_AREA)
def finish(im,mask,ink=3.6):
    a=np.minimum(im[...,3],mask); d=cv2.distanceTransform((cv2.copyMakeBorder(a,2,2,2,2,cv2.BORDER_CONSTANT,value=0)>110).astype(np.uint8),cv2.DIST_L2,5)[2:-2,2:-2]
    t=np.clip((ink+.8-d)/1.6,0,1)[...,None]; o=im.copy(); o[...,:3]=(im[...,:3]*(1-t)+np.array(INK)*t).astype(np.uint8); o[...,3]=a
    n,l,s,_=cv2.connectedComponentsWithStats((a>60).astype(np.uint8)) # drop loose specks
    for k in range(1,n):
        if s[k,4]<260: o[...,3][cv2.dilate((l==k).astype(np.uint8),np.ones((3,3)))>0]=0
    return o
def small(im,to=None):
    f=im.astype(np.float32); f[...,:3]*=f[...,3:4]/255; f=cv2.resize(f,to or (max(1,round(im.shape[1]*F)),max(1,round(im.shape[0]*F))),interpolation=cv2.INTER_AREA); f[...,:3]=np.where(f[...,3:4]>.5,f[...,:3]*255/np.maximum(f[...,3:4],.5),0); return np.clip(f,0,255).astype(np.uint8)
def cut(n,pts,src=None,ink=3.6):
    src=M if src is None else src; p=np.array(pts); x0,y0=p.min(0)-3; x1,y1=p.max(0)+3; im=src[y0:y1,x0:x1].copy(); im=finish(im,pm(im.shape,pts,(x0,y0)),ink)
    ys,xs=np.where(im[...,3]>8); im=im[ys.min():ys.max()+1,xs.min():xs.max()+1]; x0+=xs.min(); y0+=ys.min()
    out[n]=small(im); box[n]=[float(x0+im.shape[1]/2),float(y0+im.shape[0]/2),im.shape[1],im.shape[0]]
HEAD=[(985,80),(985,440),(938,478),(916,500),(908,540),(868,572),(850,584),(820,592),(800,580),(812,566),(803,553),(770,562),(735,544),(700,525),(674,517),(664,550),(645,540),(625,526),(590,527),(566,543),(562,570),(568,586),(545,600),(522,625),(500,617),(430,612),(340,560),(340,80)]
cut('Head',HEAD)
cut('HairL',[(520,170),(340,170),(340,600),(430,612),(522,625),(580,570),(560,500),(520,430),(540,340),(590,240)])
cut('HairR',[(860,150),(985,150),(985,440),(925,475),(880,470),(870,350),(860,250)])
cut('Cowl',[(566,545),(590,526),(662,519),(700,522),(735,541),(770,558),(803,552),(815,575),(822,600),(810,632),(822,660),(850,712),(864,722),(866,760),(882,800),(896,850),(884,880),(862,850),(836,822),(828,808),(800,800),(770,785),(750,771),(700,756),(668,753),(652,790),(642,823),(605,816),(585,796),(550,791),(545,771),(500,770),(455,760),(410,760),(385,786),(367,770),(393,735),(428,713),(530,620),(566,588)])
cut('Body',[(650,735),(690,748),(830,800),(862,850),(906,945),(892,986),(852,966),(830,966),(786,990),(780,1019),(755,1025),(695,1021),(712,965),(730,935),(700,905),(690,862),(655,832)])
# the bag: the glove inside it becomes another snowball, so the off hand is free to move
B=M.copy(); r=43; bx,by=592,893
yy,xx=np.mgrid[0:M.shape[0],0:M.shape[1]]; ball=M[658-r:658+r,875-r:875+r].copy()
gx,gy=548,868; reg=B[gy-r:gy+r,gx-r:gx+r]; dd=np.hypot(*np.mgrid[-r:r,-r:r]); keep=(dd<41)&(np.arange(-r,r)[:,None]+gy<905); reg[keep]=ball[keep]
over=np.hypot(xx-590,yy-898)<36; B[over]=M[over]
cut('Bag',[(530,820),(560,824),(592,836),(600,824),(628,817),(655,834),(662,853),(690,862),(700,893),(726,905),(737,932),(702,1012),(672,1042),(620,1047),(540,1022),(520,1034),(488,1053),(455,1022),(424,1014),(420,990),(440,930),(450,888),(490,868),(494,840),(512,820)],B)
cut('CapeL',[(415,748),(500,768),(560,796),(525,830),(500,862),(452,890),(442,940),(426,988),(400,988),(347,912),(350,895),(420,832),(372,788)])
cut('CapeR',[(850,820),(890,845),(907,853),(958,935),(950,962),(907,1012),(885,1050),(860,1032),(842,1002),(850,972),(890,988),(904,945),(872,880)])
cut('SkateL',[(486,1040),(600,1042),(684,1048),(668,1086),(640,1100),(634,1112),(614,1142),(606,1168),(582,1168),(572,1200),(568,1266),(556,1277),(532,1287),(516,1334),(505,1341),(494,1332),(479,1290),(486,1272),(468,1250),(468,1228),(476,1188),(488,1152),(466,1142),(461,1125),(478,1100),(471,1070)])
cut('SkateR',[(692,1036),(762,1020),(850,1000),(854,1052),(832,1084),(834,1102),(824,1136),(824,1160),(818,1166),(852,1204),(880,1214),(884,1242),(874,1252),(894,1286),(890,1302),(698,1292),(696,1274),(716,1250),(701,1236),(701,1200),(710,1166),(693,1156),(690,1140),(698,1120),(688,1096),(678,1070)])
# the fork without its bands and ball
S=M.copy(); m=np.zeros(M.shape[:2],np.uint8); cv2.fillPoly(m,[np.array([(955,618),(1004,588),(1008,606),(962,634)])],255); S[...,:3]=cv2.inpaint(M[...,:3].copy(),m,5,cv2.INPAINT_TELEA)
cut('Fork',[(925,520),(935,491),(975,491),(988,515),(985,540),(1000,620),(1014,630),(1050,586),(1044,572),(1036,548),(1045,531),(1070,524),(1099,540),(1097,573),(1087,592),(1060,637),(1030,667),(1008,682),(1016,715),(1004,752),(976,777),(955,782),(938,785),(918,778),(920,730),(925,690),(950,669),(969,667),(964,625),(946,550),(936,546)],S)
cut('Cuff',[(872,722),(890,716),(917,707),(927,720),(922,745),(930,775),(945,792),(957,778),(952,812),(928,822),(892,828),(878,806),(872,770)])
cut('Fist',[(923,692),(950,669),(972,667),(986,685),(1012,690),(1015,722),(1002,752),(975,770),(955,754),(940,752),(923,742)],S); out['Fist']=out['Fist'][:,::-1].copy()
disc=ball.copy(); disc[...,3]=np.clip((r-1-dd)*255,0,255).astype(np.uint8); t=np.clip((dd-(r-6))/2,0,1)[...,None]; disc[...,:3]=(disc[...,:3]*(1-t)+np.array(INK)*t).astype(np.uint8); out['Ball']=small(disc)
# --- faces: paint the eyes and mouth out, then draw new ones over the same skin
X0,Y0,X1,Y1=655,436,860,556; near=[(670,464),(686,448),(725,450),(760,468),(752,488),(728,500),(690,494),(674,482)]; far=[(790,500),(800,480),(822,473),(848,476),(842,496),(824,514),(800,514)]; mouth=[(732,514),(745,512),(782,528),(782,538),(765,542),(735,526)]
def canvas(w,h,fn):
    s=cairo.ImageSurface(cairo.FORMAT_ARGB32,w,h); c=cairo.Context(s); c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND); fn(c); b=np.frombuffer(s.get_data(),np.uint8).reshape(h,s.get_stride()//4,4)[:,:w].copy(); al=b[...,3:4].astype(float); q=np.where(al>0,b[...,:3][...,::-1]*255./np.maximum(al,1),0); return np.dstack([np.clip(q,0,255).astype(np.uint8),b[...,3]])
def over_(a,b): # b over a
    A=b[...,3:4]/255.; al=A+a[...,3:4]/255.*(1-A); c=(b[...,:3]*A+a[...,:3]*(a[...,3:4]/255.)*(1-A))/np.maximum(al,1e-4); return np.dstack([np.clip(c,0,255),al*255]).astype(np.uint8)
def face(n,areas,fn):
    im=M[Y0:Y1,X0:X1].copy(); mk=np.zeros(im.shape[:2],np.uint8)
    for a in areas: cv2.fillPoly(mk,[np.array(a)-np.array([X0,Y0])],255)
    skin=np.array([232,166,150]); g=np.linspace(1.02,.98,im.shape[0])[:,None,None]; im[...,:3]=np.clip(np.where(mk[...,None]>0,skin*g,im[...,:3]),0,255)
    im[...,3]=cv2.GaussianBlur(mk,(5,5),0); o=over_(im,canvas(X1-X0,Y1-Y0,lambda c:(c.translate(-X0,-Y0),fn(c)))); out[n]=small(o); box[n]=[(X0+X1)/2,(Y0+Y1)/2,X1-X0,Y1-Y0]
def stroke(c,w,*p): c.move_to(*p[0]); (c.curve_to(*p[1],*p[2],*p[3]) if len(p)==4 else [c.line_to(*q) for q in p[1:]]); rgb(c,INK); c.set_line_width(w); c.stroke()
def shut(c): stroke(c,6.5,(676,470),(695,494),(728,496),(752,478)); stroke(c,3,(676,470),(671,466)); stroke(c,6,(797,496),(806,511),(826,510),(842,490))
face('FaceBlink',[near,far],shut)
def shout(c): c.move_to(738,517); c.curve_to(752,508,776,518,786,530); c.curve_to(784,552,752,552,738,517); c.close_path(); rgb(c,(110,34,44)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke(); c.arc(764,538,8,0,2*math.pi); rgb(c,(214,104,104)); c.fill()
face('FaceShout',[mouth],shout)
def hurt(c):
    stroke(c,6.5,(682,458),(738,476),(684,492)); stroke(c,6,(842,480),(802,494),(838,508)); c.move_to(738,520); c.curve_to(752,514,774,520,786,530); c.line_to(780,543); c.curve_to(766,540,750,534,736,530); c.close_path(); rgb(c,(250,240,232)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.6); c.stroke(); stroke(c,2.4,(738,526),(782,537))
face('FaceHurt',[near,far,mouth],hurt)
# --- drawn pieces (only show when something moves)
def sleeve(c): c.new_path(); c.arc(30,30,25,math.pi,0); c.line_to(55,96); c.arc(30,96,25,0,math.pi); c.close_path(); rgb(c,TEAL); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke(); stroke(c,2,(17,30),(20,92)); rgb(c,(86,116,124)); c.rectangle(36,26,5,66); c.fill()
out['Sleeve']=canvas(60,126,sleeve)
def pant(c): c.new_path(); c.arc(34,34,29,math.pi,0); c.line_to(63,92); c.arc(34,92,29,0,math.pi); c.close_path(); rgb(c,NAVY); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke(); stroke(c,2,(22,40),(26,90)); rgb(c,(84,76,102)); c.rectangle(42,30,6,58); c.fill()
out['Pant']=canvas(68,126,pant)
def cuffb(c):
    c.rectangle(4,4,52,24); rgb(c,IVORY); c.fill_preserve(); rgb(c,INK); c.set_line_width(3.6); c.stroke()
    for x in (17,30,43): stroke(c,2,(x,5),(x,27))
out['CuffB']=canvas(60,32,cuffb)
def coat(c):
    c.move_to(44,6); c.line_to(170,6); c.curve_to(196,60,206,120,210,150); c.line_to(8,140); c.curve_to(16,90,30,50,44,6); c.close_path(); rgb(c,(44,66,78)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
    for x,y in ((62,60),(112,40),(160,60)): stroke(c,2.4,(x,y),(x-(110-x)*.25,140))
    for i in range(8): x=6+i*26; c.move_to(x,132+i); c.line_to(x+26,133+i); c.curve_to(x+27,152+i,x+24,164+i,x+13,164+i); c.curve_to(x+2,164+i,x-1,150+i,x,132+i); c.close_path(); rgb(c,(214,178,156)); c.fill_preserve(); rgb(c,INK); c.set_line_width(3); c.stroke()
out['Coat']=canvas(222,178,coat)
def neck(c): c.save(); c.translate(70,34); c.scale(66,30); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(40,60,72)); c.fill_preserve(); rgb(c,INK); c.set_line_width(4); c.stroke()
out['Neck']=canvas(140,68,neck)
def band(c): c.rectangle(2,2,60,8); rgb(c,(232,200,170)); c.fill_preserve(); rgb(c,INK); c.set_line_width(2.6); c.stroke()
out['Band']=canvas(64,12,band)
# --- effects (white ones are tinted when drawn)
Z=zipfile.ZipFile(ROOT+'/art/HeroSheets/Riftwalker/Riftwalker-Motion.zip'); sh=lambda n:np.array(Image.open(io.BytesIO(Z.read('Riftwalker-Motion/Sheets/'+n+'.png'))).convert('RGBA')); P,BT,H=sh('Puffs'),sh('Bits'),sh('HaloB'); g=lambda s,x,y,w,h,to:small(s[y:y+h,x:x+w].copy(),to)
for i,(x,y) in enumerate([(888,132),(888,396),(888,660),(724,164),(724,428),(724,692),(520,824),(520,560)]): q=g(P,x,y,128,128,(76,76)); q[...,:3]=np.clip(q[...,:3].astype(int)+34,0,255); out['fxSnow%d'%i]=q
out['fxStar']=g(H,680,800,200,200,(90,90)); out['fxGlow']=g(P,724,0,160,160,(64,64)); out['fxRing']=g(P,260,0,256,256,(150,150)); out['fxStreak']=g(BT,304,972,256,32,(140,18)); out['fxBall']=out['Ball']
def flake(c):
    for w,col in ((11,(70,140,190)),(6,(255,255,255))):
        for k in range(6):
            a=math.pi*k/3; u=lambda d,o=0:(42+math.cos(a+o)*d,42+math.sin(a+o)*d); c.move_to(42,42); c.line_to(*u(35)); 
            for d in (17,27): e=u(d); [ (c.move_to(*e),c.line_to(e[0]+math.cos(a+o)*9,e[1]+math.sin(a+o)*9)) for o in (.85,-.85)]
        rgb(c,col); c.set_line_width(w); c.stroke()
out['fxFlake']=canvas(84,84,flake)
def shard(p,l): return canvas(40,40,lambda c:(c.move_to(*p[0]),[c.line_to(*q) for q in p[1:]],c.close_path(),rgb(c,(128,200,236)),c.fill_preserve(),rgb(c,(36,84,130)),c.set_line_width(2.6),c.stroke(),c.move_to(*l[0]),[c.line_to(*q) for q in l[1:]],c.close_path(),rgb(c,(238,252,255)),c.fill()))
out['fxShard0']=shard([(20,3),(30,22),(18,37),(9,20)],[(20,8),(24,21),(18,30),(14,20)]); out['fxShard1']=shard([(6,28),(18,6),(35,18),(24,33)],[(12,26),(19,12),(26,18),(20,27)])
def spray(c): # ice thrown up by a hard stop
    r=np.random.RandomState(4)
    for i in range(15): a=math.radians(-5-i*4.4); L=(150-i*6.5)*(.6+.4*r.rand()); w=.04+.04*r.rand(); c.move_to(6,112); c.line_to(6+math.cos(a-w)*L*.8,112+math.sin(a-w)*L*.62); c.line_to(6+math.cos(a)*L,112+math.sin(a)*L*.7); c.line_to(6+math.cos(a+w)*L*.8,112+math.sin(a+w)*L*.62); c.close_path()
    rgb(c,(255,255,255)); c.fill()
out['fxSpray']=canvas(160,118,spray)
def slick(c): # a patch of ice with blade marks
    c.save(); c.translate(110,30); c.scale(106,25); c.arc(0,0,1,0,2*math.pi); c.restore(); rgb(c,(196,234,250),.7); c.fill_preserve(); rgb(c,(255,255,255)); c.set_line_width(3); c.stroke()
    for a,b,q in (((30,34),(180,18),(100,10)),((50,44),(196,34),(120,28)),((44,20),(120,12),(80,10))): c.move_to(*a); c.curve_to(*q,*q,*b); rgb(c,(255,255,255)); c.set_line_width(2.4); c.stroke()
out['fxSlick']=canvas(220,60,slick)
def sweep(c): c.move_to(20,6); c.curve_to(112,18,124,170,20,194); c.curve_to(84,156,84,52,20,6); c.close_path(); rgb(c,(255,255,255)); c.fill()
out['fxSweep']=canvas(112,200,sweep)
names=list(out); pk=rectpack.newPacker(rotation=False)
for k,n in enumerate(names): pk.add_rect(out[n].shape[1]+3,out[n].shape[0]+3,k)
pk.add_bin(1020,1020); pk.pack(); rl=pk.rect_list(); assert len(rl)==len(names),(len(rl),len(names))
sheet=np.zeros((1024,1024,4),np.uint8); regs={}
for _,x,y,w,h,k in rl: o=out[names[k]]; sheet[y+2:y+2+o.shape[0],x+2:x+2+o.shape[1]]=o; regs[names[k]]=[x+2,y+2,o.shape[1],o.shape[0]]
here=os.path.dirname(os.path.abspath(__file__)); Image.fromarray(sheet).save(here+'/Sheet.png'); json.dump({'regions':regs,'art':box},open(here+'/regions.json','w'))
if len(sys.argv)>1: bg=Image.new('RGBA',(1024,1024),(200,120,200,255)); bg.alpha_composite(Image.fromarray(sheet)); bg.convert('RGB').save(sys.argv[1])
print(len(names)); print(box)
