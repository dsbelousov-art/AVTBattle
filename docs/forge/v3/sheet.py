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
def paste(name,w,i,x,y):
 src=Image.open(sys.argv[1]+'/'+name+'/'+name+'.png').convert('RGBA')
 tile=src.crop((i*w,0,i*w+w,src.height))
 im.paste(tile,(x,y),tile)
for i in range(6):
 x=23+i*114
 frame(x,199,106,65,0,2)
 paste('materials',98,i,x+4,203)
frame(23,382,389,105,13)
frame(423,382,274,105,13)
for i in range(4):
 paste('buttons',163,i,23+i*171,309)
 paste('icons',40,i,443+i*64,418)
im=im.resize((1440,1024),Image.Resampling.NEAREST)
d=ImageDraw.Draw(im)
def t(x,y,s,size=18,k=9,f='Arial',anchor='lm'):
 font=ImageFont.truetype('/System/Library/Fonts/Supplemental/'+f+'.ttf',size)
 d.text((2*x,2*y),s,c[k],font,anchor=anchor)
t(23,23,'Т Р И   Т В Е Р Д Ы Н И      /      Л И С Т   0 3     •     P I X E L B O L T',17,8,'Arial Bold')
t(22,56,'Кузница легенд',65,9,'Georgia Bold')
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
im.save(sys.argv[2])

