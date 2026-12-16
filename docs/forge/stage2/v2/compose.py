from PIL import Image,ImageDraw,ImageFont,ImageOps
from pathlib import Path
import math,random,sys
random.seed(31)
r=random.randint
root=Path(sys.argv[1])
kit=root/'docs/forge/v3'
C=['#'+v for v in '111725 202D45 394B68 686B79 48484D 38251F 79503A 987044 C69448 E2CDA7 777044 AD3937 F29128 182136 96918B 57362A A97248 29364C D1AA72 82342D F7DFAD 281B20 46312F 372D33 473739 554039 6D5040 997259 99B8CC EC957B 94C2A3'.split()]
im=Image.new('RGB',(680,540),C[0]);d=ImageDraw.Draw(im)
def b(x,y,w,h,k):d.rectangle((x,y,x+w-1,y+h-1),C[k])
def l(k,*a):d.line(a,C[k])
def p(k,*a):d.polygon(a,C[k])
def paste(src,x,y):
 src=src.convert('RGBA');im.paste(src,(x,y),src)
def resize(src,w,h):return src.resize((w,h),0)
def box(x,y,w,h,k=13,edge=7):
 for a,i in enumerate([5,edge,0,k]):b(x+a,y+a,w-2*a,h-2*a,i)
 for u in (x+3,x+w-4):
  for v in (y+3,y+h-4):b(u-1,v-1,3,3,5);b(u-1,v-1,2,2,7);b(u-1,v-1,1,1,9)
def icon(i,x,y,z):
 paste(resize(Image.open(kit/'icons.png').crop((40*i,0,40*i+40,40)),z,z),x,y)
def unit(name,x,y,s=2,flip=False):
 a=Image.open(root/'assets/tiny_rpg'/name/'idle.png').convert('RGBA').crop((0,0,100,100))
 a=a.crop(a.getbbox())
 if flip:a=ImageOps.mirror(a)
 paste(resize(a,a.width*s,a.height*s),x-a.width*s//2,y-a.height*s)
def button(x,y,w,h,i):
 a=Image.open(kit/'buttons.png').crop((i*163,0,i*163+163,36))
 for left,right,xx,ww in [(0,30,0,30),(30,133,30,w-60),(133,163,w-30,30)]:paste(resize(a.crop((left,0,right,36)),ww,h),x+xx,y)
# Дубовые балки и верхняя панель
for y in range(0,540,14):
 b(0,y,680,13,5)
 for j in range(46):b(r(0,645),y+r(0,11),r(8,33),1,random.choice([15,21]))
box(6,5,668,62)
for x in [237,447,574]:b(x,14,1,24,2)
for i in range(3):b(57+i*204,45,202,16,1 if i==0 else 0)
b(57,60,202,1,8)
# Знамя
for x in range(17,51):
 y=62-abs(34-x)//2
 b(x,7,1,y-7,[1,2,1,17,1][(x-17)//7])
 b(x,41-(x-17),1,10,9)
for x in (23,34,45):p(1,x-3,63-x,x,60-x,x+3,63-x,x,66-x)
b(14,7,40,2,7)
icon(0,469,13,24)
# Левая колонка
box(6,71,212,463)
b(16,109,192,1,2)
for j,name in enumerate(['soldier','archer','priest','lancer','lancer']):
 y=122+j*46
 box(14,y,196,43,0,2)
 b(18,y+4,39,35,17)
 unit(name,37,y+37,1)
 if j>2:icon(0 if j==3 else 3,46,y+22,15)
b(17,360,190,1,2)
button(14,431,196,38,1)
for i in range(3):box(14+66*i,500,64,24,1,2)
# Поле боя
box(220,71,454,339)
paste(Image.open('build/valley.png'),225,76)
for y in range(196,405):
 v=y-196
 b(225,y,444,1,23 if v<22 or v>186 else 24)
 for _ in range(17):
  x=r(226,653);b(x,y,r(2,14),1,random.choice([23,25,25,22]))
for j in range(13):
 y=203+j*15
 for x in range(230+j%2*13,637,34):
  v=y+r(-3,3);l(22,x,v,x+21,v,x+27,v-2);b(x+4,v+1,13,1,26)
for x,y,n,s,enemy in [(317,260,'archer',2,0),(375,262,'soldier',2,0),(315,341,'priest',2,0),(375,340,'soldier',2,0),(506,248,'armored_orc',2,1),(559,249,'armored_orc',2,1),(612,248,'skeleton_archer',2,1),(607,308,'skeleton_archer',2,1),(607,368,'skeleton_archer',2,1),(506,367,'armored_orc',2,1),(559,370,'armored_orc',2,1),(519,315,'orc',3,1)]:
 d.ellipse((x-19,y-5,x+19,y+3),C[21]);unit(n,x,y,s,enemy)
 b(x-14,y+5,28,4,0);b(x-13,y+6,26,2,29 if enemy else 30)
box(232,83,103,20,0,2);box(540,83,121,20,0,2)
box(220,412,454,122,0,2)
cards=Image.open('build/cards.png')
for j in range(5):
 a=min(j,3)*84
 paste(cards.crop((a,0,a+84,116)),229+j*88,415)
im=resize(im,1360,1080);d=ImageDraw.Draw(im)
def t(x,y,s,size=18,k=9,f='Arial',anchor='lm'):
 font=ImageFont.truetype('/System/Library/Fonts/Supplemental/'+f+'.ttf',size)
 d.text((x*2,y*2),s,C[k],font,anchor=anchor)
def m(x,y,s,size=18,k=9,f='Arial'):t(x,y,s,size,k,f,'mm')
G='Georgia Bold';A='Arial Bold'
t(64,25,'Кузница легенд',34,20,G);m(342,25,'Волна 5 из 15',27,9,G)
t(500,21,'184',27,20,G);t(500,35,'За победу  +60',16,18)
m(624,25,'♫   Звук вкл.',18,9,A)
for i,s in enumerate(['I    ПОДКРЕПЛЕНИЯ','II    АВТОБОЙ','III    РЕЗУЛЬТАТ']):m(158+i*204,53,s,16,20 if not i else 28,A)
t(16,88,'Подкрепления',25,20,G);t(17,101,'Осталось призывов   2 / 2',17,28)
t(17,116,'ПЕРВЫЙ ПРИЗЫВ БЕСПЛАТНО',15,18,A)
for i,(a,q,n) in enumerate([('Рыцари','2 бойца',5),('Стрелки','2 бойца',4),('Знахари','2 бойца',2),('Латник','1 боец и 4 золота',2),('Латник','1 боец и +25% урона',2)]):
 y=122+i*46;t(63,y+15,a,21,20,G);t(63,y+29,q,17,28);m(188,y+14,"Запас",15,28);m(188,y+28,str(n),19,18,A)
t(18,375,'В строю  ·  4 бойца',22,9,G);t(18,391,'2 рыцаря, стрелок и знахарь',18,28)
t(18,414,'Последний призыв начнёт бой.',18,18)
m(112,450,'Начать бой',24,20,G);m(112,482,'Лента   15 / 20',17,28)
for j,s in enumerate(['Рюкзак  0','Отладка','Выход']):m(46+j*66,512,s,16)
m(283,93,'ВАШ ОТРЯД   4',16,28,A);m(600,93,'ОРК-КРУШИТЕЛЬ',16,29,A)
for j,(name,lines) in enumerate([
 ('Лечение области',['+55 здоровья всем','в области, включая','врагов.']),
 ('Метеоритный удар',['75 урона через 1 с','обеим сторонам.','Огонь на 5 с.']),
 ('Стена',['На 12 с блокирует','путь бойцам','обеих армий.'])]):
 x=271+j*88
 size=17
 while ImageFont.truetype('/System/Library/Fonts/Supplemental/Georgia Bold.ttf',size).getlength(name)>139:size-=1
 m(x,483,name,size,20,G)
 for a,s in enumerate(lines):
  assert ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',15).getlength(s)<=142,s
  m(x,498+9*a,s,15,5)
for j in range(2):
 x=535+j*88
 m(x,487,'Слот '+str(4+j),19,28,G)
 m(x,498,'Заклинательный',16,28)
 m(x,507,'зал',16,28)
 m(x,519,'Уровень '+str(j+1),16,9,A)
im.save('campaign.png')
im.crop((440,820,1352,1072)).save('hand.png')
