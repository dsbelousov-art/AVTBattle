"""Знак Властелина и графика разлома для рецептов Pixelbolt."""
import math
import random

def tint(recipe, colors):
    recipe['palette'].update({'p'+str(i): '#'+code for i,code in colors.items()})

def polygon(ops, color, *points):
    ops.append(dict(op='polygon',color='p'+str(color),points=list(points),filled=True))

def disc(ops, x,y,r,color):
    ops.append(dict(op='ellipse',color='p'+str(color),x=x-r,y=y-r,w=2*r+1,h=2*r+1,filled=True))

def eye(ops,x,y,r):
    def shape(c,*pts):
        polygon(ops,c,*[(x+round(u*r/16),y+round(v*r/16)) for u,v in pts])
    shape(0,(-16,-7),(-10,-5),(0,-9),(10,-5),(16,-7),(12,1),(0,10),(-12,1))
    shape(11,(-14,-4),(-7,-3),(0,-6),(7,-3),(14,-4),(9,2),(0,7),(-9,2))
    shape(12,(-11,-1),(0,-5),(11,-1),(0,6))
    disc(ops,x,y,round(r*.27),20)
    shape(0,(0,-6),(2,0),(0,6),(-2,0))

def heraldry(name,recipe):
    if name not in ('crest','recruits','panels','buttons','spells'):
        return
    tint(recipe,{0:'100c1e',1:'2c1d40',2:'523564',5:'24152d',6:'55314a',7:'975371',
                 8:'d68666',11:'da2859',12:'ff783f',13:'221931',15:'392039',17:'302342',
                 18:'ffbf84',20:'fff1b7',28:'77549c'})
    if name=='crest':
        ops=[]
        recipe['frames'][0]['ops']=ops
        for sign in (-1,1):
            def wing(c,*pts):
                polygon(ops,c,*[(21+sign*x,y) for x,y in pts])
            wing(0,(0,51),(19,29),(21,3),(10,16),(0,0))
            wing(18,(0,49),(17,29),(20,6),(10,19),(0,2))
            wing(15,(0,46),(15,29),(18,12),(9,22),(0,6))
            wing(28,(0,42),(11,28),(7,19),(0,10))
            wing(0,(0,40),(10,28),(0,14))
            wing(12,(0,46),(5,37),(0,40))
            wing(20,(0,12),(2,9),(0,5))
        eye(ops,21,25,17)
    if name=='recruits':
        recipe['palette'].update(s='#c2a9ef',t='#9068b5',u='#46305d')
        eye(recipe['frames'][0]['ops'],17,15,10)
        eye(recipe['frames'][2]['ops'],17,15,10)
    if name=='spells':
        recipe['palette'].update({'А':'#10091c','Б':'#322043','В':'#c72c5f','Г':'#7b244d',
            'Д':'#ff6238','Ж':'#473378','Л':'#332046','М':'#7850c6','Ч':'#251536',
            'Ш':'#933ca5','Щ':'#1c102a','Ы':'#592255','Ь':'#e05bca','Э':'#59395d',
            'Ю':'#9973a5','Я':'#debbd8'})

def spell(ops,key,rows):
    family=key.split('_')[0]
    if family in ('summon','revive','healing','heal','rage','dome','haste'):
        # Врата с разным числом печатей для каждого уровня.
        tone={'heal':32,'healing':32,'revive':35,'dome':38,'haste':12,'summon':39}.get(family,11)
        tone={'summon_demon':12,'summon_necromancer':33}.get(key,tone)
        rng=random.Random(key)
        for i in range(40):
            x,y=rng.randint(9,74),rng.randint(10,57)
            if ((x-42)/33)**2 + ((y-44)/37)**2 < 1:
                disc(ops,x,y,0,rng.choice([tone,7,18]))
        for side in (-1,1):
            for i in range(4):
                x=42+side*(24+i*3)
                y=27+i*6
                polygon(ops,28,(x,y),(x-side*9,y+8),(x-side*6,y+11))
        for r,c in [(24,0),(23,28),(21,1),(19,tone),(18,0)]:
            disc(ops,42,33,r,c)
        for i in range(12):
            a=math.pi*i/6
            disc(ops,42+round(21*math.cos(a)),33+round(21*math.sin(a)),1,18)
        if family in ('healing','heal'):
            for r,c in [(14,11),(10,12),(6,20)]:
                polygon(ops,c,(42,32-r),(42+r,34),(42,45),(42-r,34))
            for w,h in [(3,10),(10,3)]:
                ops.append(dict(op='rect',x=42-w,y=33-h,w=w*2+1,h=h*2+1,color='p34',filled=True))
        elif family=='revive':
            polygon(ops,32,(42,16),(55,32),(47,29),(47,42),(42,49),(37,42),(37,29),(29,32))
            eye(ops,42,33,10)
        elif family=='haste':
            for y in (22,31,40):
                polygon(ops,12,(30,y+7),(42,y-2),(54,y+7),(42,y+3))
        elif key=='summon_demon':
            for side in (-1,1):
                def horn(c,*pts):
                    polygon(ops,c,*[(42+side*x,y) for x,y in pts])
                horn(18,(15,18),(14,26),(8,29),(11,34),(17,28))
                horn(11,(0,23),(6,28),(14,29),(10,39),(0,49))
                horn(12,(0,23),(4,30),(10,31),(0,35))
                horn(0,(1,36),(12,31),(8,38),(2,39))
                horn(20,(2,36),(10,33),(7,36),(3,37))
                horn(0,(0,41),(6,39),(3,43),(0,44))
        elif key=='summon_necromancer':
            polygon(ops,32,(42,16),(52,24),(58,43),(42,49),(26,43),(32,24))
            polygon(ops,30,(42,19),(51,28),(55,44),(42,49),(29,44),(33,29))
            polygon(ops,0,(42,23),(51,31),(52,43),(42,49),(32,43),(33,31))
            disc(ops,42,33,8,34)
            polygon(ops,33,(37,36),(47,36),(46,43),(38,43))
            for x in (38,46):
                disc(ops,x,34,3,0)
                disc(ops,x,34,1,33)
            polygon(ops,0,(42,36),(44,39),(40,39))
            for x in (40,44):
                polygon(ops,0,(x,40),(x+1,44),(x-1,44))
        elif key=='summon_lancer':
            polygon(ops,20,(42,15),(47,28),(44,31),(44,47),(40,47),(40,31),(37,28))
            polygon(ops,11,(31,36),(42,39),(53,36),(42,44))
        elif family=='rage':
            for x in (31,39,47):
                polygon(ops,11,(x,47),(x+3,26),(x+9,20),(x+4,40))
        else:
            if family=='dome':
                disc(ops,42,33,16,28)
                disc(ops,42,36,14,1)
            eye(ops,42,33,15)
        rank = int(key[-1]) if key[-1].isdigit() else 0
        count=rank if family!='summon' else {3:1,5:2,8:3}.get(rank,0)
        for i in range(count):
            x=42+(2*i-count+1)*5
            disc(ops,x,51,4,0)
            polygon(ops,20,(x-3,51),(x,48),(x+3,51),(x,54))
    else:
        ops.append(dict(op='grid', x=0, y=0, rows=rows))
    if family=='armor':
        eye(ops,42,32,10)
    elif family=='xp':
        eye(ops,42,25,10)

def landscape(recipe):
    tint(recipe,{0:'100c1c',1:'20122f',2:'392050',30:'62275a',31:'aa305a',32:'ff6344',
                 11:'d21f58',12:'ff7135',13:'211431',17:'301d43',18:'ef8869',20:'fff6ad',
                 28:'5d377b',33:'432654',34:'c23c51'})
    ops=recipe['frames'][0]['ops']
    rng=random.Random(44)
    for i in range(85):
        x,y=rng.randint(1,498),rng.randint(2,34)
        ops.append(dict(op='pixel',x=x,y=y,color=rng.choice(['p18','p30','p31'])))
    for r,c in [(23,31),(21,12),(20,0),(17,1),(14,0)]:
        disc(ops,285,42,r,c)
    eye(ops,285,42,16)
    for x,y,r in [(285,12,4),(257,42,2),(313,42,2),(248,30,3),(321,25,3),(285,67,3)]:
        polygon(ops,12,(x-r,y),(x,y-r*2),(x+r,y),(x,y+r*2))
