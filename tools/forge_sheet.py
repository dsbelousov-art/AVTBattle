from PIL import Image,ImageDraw,ImageFont
import random,math,sys
random.seed(8)
r=random.randint
p='111725 202D45 394B68 686B79 48484D 38251F 79503A 987044 C69448 E2CDA7 777044 AD3937 F29128 182136 96918B 57362A A97248 29364C D1AA72 82342D F7DFAD'.split()
c=['#'+v for v in p]
im=Image.new('RGB',(720,512),c[0])
d=ImageDraw.Draw(im)
def b(x,y,w,h,k):
 if h>0 and w>0:d.rectangle((x,y,x+w-1,y+h-1),c[k])
def poly(k,*a):d.polygon(a,c[k])
def dia(x,y,n,k):poly(k,x-n,y,x,y-n,x+n,y,x,y+n)
def frame(x,y,w,h,k,e=7):
 for a,f in enumerate([e,5,0,k]):b(x+a,y+a,w-2*a,h-2*a,f)
 for u in (x+3,x+w-4):
  for v in (y+3,y+h-4):dia(u,v,2,e);b(u,v,1,1,9)
# Долина в сумерках
for i,k in enumerate([1,17,2,3,11,16,8]):b(350,12*i,370,108-12*i,k)
for i in range(60):
 y=r(8,70);b(r(355,710),y,r(5,55),r(1,3),[1,17,2,3,11,16][y//12])
for j,k in enumerate([2,17,13,0]):
 for x in range(350,720):
  y=int(66+j*11+11*math.sin(x/39+j)+4*math.cos(x/11))+r(-2,2)
  b(x,y,1,114-y,k)
  if j==2 and r(0,3)==1:poly(k,x-3,y+2,x,y-r(4,13),x+3,y+2)
for x,y,w in [(494,66,21),(515,53,28),(556,45,24),(533,71,26),(582,61,17)]:
 b(x,y,w,106-y,0);b(x+1,y,w//2,102-y,3);b(x+w//2,y,w//2-1,102-y,4)
 for i in range(36):b(r(x+1,x+w-5),r(y,101),4,1,random.choice([2,4,14]))
 poly(0,x-3,y,x+w//2,y-w,x+w+3,y);poly(2,x,y-2,x+w//2,y-w+3,x+w//2,y-2)
 d.line((x-2,y-1,x+w//2,y-w),c[16]);b(x-1,y,w+2,3,5)
 for a in range(x+4,x+w-2,6):b(a,y+6,3,7,0);b(a,y+7,2,4,random.choice([12,20,0]))
b(340,0,24,112,0)
for x in range(350,720):
 y=int(108-21*math.exp(-((x-550)/62)**2))+r(-2,2)
 b(x,y,1,115-y,0)
 if x<455:b(x,0,1,int(114-(x-350)*1.07),0)
# Знамя
b(685,10,5,103,5);b(686,10,1,103,16);dia(687,10,5,7);dia(686,9,3,18)
for u in range(85):
 v=int(22+4*math.sin(u/16)-u/19)
 for y in range(57):
  if u<19-abs(y-28)*.69:continue
  band=abs(y-56+u*.68)<11 and all(abs(u-a)+abs(y-round(56-a*.68))>5 for a in (23,44,65))
  k=([7,18,9] if band else [13,1,2])[int((math.sin(u/7)+1)*1.42)]
  b(601+u,v+y,1,1,7 if y in (0,55) else k)
b(22,112,676,1,7)
for a in (23,360,697):dia(a,112,3,8)
for i in range(13):b(23+i*52,134,49,21,2);b(24+i*52,135,47,19,i)
# Фактуры
for i in range(6):
 x=23+114*i;frame(x,199,106,65,0,2);x+=4
 if i==0:
  for y in (203,222,241):
   b(x,y,98,18,15);b(x,y,98,2,16)
   for _ in range(50):
    a=x+r(0,80);v=y+r(2,16);d.line((a,v,a+7,v-1,a+r(9,17),v-1),c[random.choice([5,6,6,16])])
  b(x+65,203,13,57,0);b(x+66,203,10,57,4);b(x+66,203,1,57,14)
  for y in (211,231,250):dia(x+71,y,3,0);dia(x+71,y-1,2,7)
 elif i==1:
  for j in range(4):
   a=x;y=203+j*14
   while a<x+90:
    z=min(x+97,a+r(17,38));poly(4,a,y+2,a+2,y,z-2,y,z-1,y+10,z-4,y+12,a+1,y+12)
    b(a+2,y+1,z-a-5,8,3);b(a+3,y,z-a-6,1,14)
    for _ in range(6):b(r(a+1,z-5),y+r(2,11),4,1,random.choice([4,3,10 if j>1 else 3]))
    a=z+1
 elif i in (2,3):
  lo,m,h=(17,4,3) if i==2 else (5,6,7)
  b(x,203,98,57,lo);b(x,206,98,49,m)
  for _ in range(120):b(r(x,x+89),r(206,252),r(2,8),r(1,2),random.choice([h,lo]))
  for y in (208,244):
   b(x,y,98,12,0);b(x,y,98,9,h);b(x,y,98,1,14 if i==2 else 18)
   for a in (9,48,88):dia(x+a,y+5,3,0);dia(x+a,y+4,2,18)
  for a in (29,49,69):dia(x+a,231,8,lo);dia(x+a,230,6,h);dia(x+a,230,4,m)
 elif i==4:
  for a in range(98):
   v=math.sin(a/6)+.4*math.sin(a/3)
   b(x+a,203,1,57,[13,1,2,17][int(v+2)])
   b(x+a,227+int(v*3),1,7,[7,18,9,18][int(v+2)])
   if a%4<2:b(x+a,254+int(v),1,1,18)
 else:
  b(x,203,98,57,18);b(x+3,206,92,51,9)
  for _ in range(90):b(r(x,x+93),random.choice([r(203,209),r(252,258)]),4,2,18)
  for a in range(57):b(x+37+a//7,203+a,2,1,18)
  for a in range(5):b(x+9,215+a*6,r(21,58),1,7)
  for n,k in [(13,5),(12,11),(9,19),(7,11)]:d.ellipse((x+74-n,237-n,x+74+n,237+n),c[k])
  dia(x+74,237,5,19);dia(x+74,236,3,8)
for i in range(4):
 x=23+171*i;frame(x,309,163,36,[15,6,5,13][i],[7,8,6,2][i])
 b(x+6,313,151,1,[6,18,0,17][i])
 for a in (13,149):dia(x+a,327,4,[7,8,6,2][i]);dia(x+a,327,2,0)
frame(23,382,389,105,13);frame(423,382,274,105,13)
for x in (463,527,591,655):dia(x,438,28,2);dia(x,438,26,0)
for x,y in [(458,445),(458,440),(458,435),(469,446)]:
 for h,k in [(3,6),(1,8),(0,18)]:d.ellipse((x-10,y-6+h,x+10,y+4+h),c[k])
 dia(x,y-1,4,7)
for n,k in [(16,8),(14,1),(10,2)]:poly(k,527-n,441-n,527+n,441-n,525+n,442,527,440+n,529-n,442)
dia(527,438,7,9)
b(586,423,11,12,14);b(585,422,13,4,7)
for n,k in [(12,14),(10,19),(8,11)]:d.ellipse((591-n,441-n,591+n,441+n),c[k])
b(584,435,3,6,9)
poly(11,642,444,646,429,650,435,656,419,667,439,665,449,655,454,646,451)
poly(12,647,446,655,429,662,444,655,453);dia(655,446,4,20)
im=im.resize((1440,1024),Image.Resampling.NEAREST)
d=ImageDraw.Draw(im)
def t(x,y,s,size=18,k=9,f='Arial',anchor='lm'):
 font=ImageFont.truetype('/System/Library/Fonts/Supplemental/'+f+'.ttf',size)
 d.text((2*x,2*y),s,c[k],font,anchor=anchor)
t(23,23,'Т Р И   Т В Е Р Д Ы Н И      /      Л И С Т   0 1',17,8,'Arial Bold')
t(22,56,'Властелин Хаоса',65,9,'Georgia Bold')
t(24,90,'Обжитая суровость    •    Свет и материалы пограничья',21,18,'Georgia')
for y,s in [(124,'01     ПАЛИТРА'),(188,'02     МАТЕРИАЛЫ'),(297,'03     СОСТОЯНИЯ КНОПКИ')]:t(23,y,s,17,8,'Arial Bold')
for i,v in enumerate(p[:13]):t(47+52*i,164,'#'+v,16,9,'Arial','mm')
for i,s in enumerate(['Тёмный дуб','Кладка','Железо','Бронза','Шерсть','Пергамент']):t(76+i*114,274,s,20,9,'Georgia','mm')
for i,s in enumerate(['Обычная','Наведение','Нажатие','Недоступна']):
 t(104+i*171,327+2*(i==2),'Начать бой',24,14 if i==3 else 20,'Arial Bold','mm')
 t(104+i*171,357,s,18,9,'Arial','mm')
t(38,399,'04     ТИПОГРАФИКА',16,8,'Arial Bold')
t(38,424,'Казна отряда',38,9,'Georgia Bold')
t(38,448,'Выберите постоянное улучшение',23,20)
t(38,469,'Волна 5 из 15     •     Уровень отряда 3',19,18)
t(438,399,'05     ПИКТОГРАММЫ',16,8,'Arial Bold')
for i,s in enumerate(['Золото','Защита','Зелье','Огонь']):t(463+i*64,475,s,17,9,'Arial','mm')
im.save(sys.argv[1])

