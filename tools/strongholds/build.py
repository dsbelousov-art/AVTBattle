"""Сборка интерфейса через Pixelbolt 0.25.0. Запуск из любого каталога."""
import json, os, subprocess, tempfile, shutil, math
from pathlib import Path
from copy import deepcopy

root = Path(__file__).resolve().parents[2]
out = root / 'assets/strongholds'
out.mkdir(parents=True, exist_ok=True)
cli = os.getenv('PIXELBOLT', str(Path.home() / 'Applications/PixelboltStudio/pixelbolt'))
v6 = root / 'docs/forge/stage2/v6'
kit = root / 'docs/forge/v3'
def read(path):
    return json.loads(path.read_text())
data = read(root / 'data/balance.json')
catalog = {}
def export(name, recipe, columns):
    ids = [f['name'] for f in recipe['frames']]
    assert len(set(ids)) == len(ids)
    catalog[name] = dict(ids=ids, columns=columns, w=recipe['width'], h=recipe['height'])
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / (name+'.json')
        path.write_text(json.dumps(recipe))
        def run(*args):
            return json.loads(subprocess.check_output([cli, *args]))
        result = run('validate', path)
        assert not result.get('warnings'), result
        run('inspect',path,'--native','--diagnostics','--out',Path(tmp)/'inspect.png')
        run('render',path,'--plain','--scale','1','--columns',str(columns),'--out',Path(tmp)/'export')
        shutil.copyfile(Path(tmp)/'export'/(recipe['name']+'.png'),out/(name+'.png'))
        print(name,len(ids),flush=True)

for name,cols in [('crest',1),('recruits',5),('buttons',4),('materials',6),('icons',4)]:
    export(name,read((v6 if name in ['crest','recruits'] else kit)/(name+'.json')),cols)

cards=read(v6/'cards.json')
palette=cards['palette'].copy()
palette.update(p38='#9365A7',p39='#DEB7EB',p40='#507697',p41='#F2A85C')
def recipe(name,w,h):
    return dict(version=1,name=name,width=w,height=h,palette=palette,frames=[],animations={})
def frame(sheet,name):
    global ops
    ops=[]
    sheet['frames'].append(dict(name=name,ops=ops))
def shape(op,c,**kwargs):
    ops.append(dict(op=op,color='p'+str(c),**kwargs))
def rect(x,y,w,h,c):
    shape('rect',c,x=x,y=y,w=w,h=h,filled=True)
def disc(x,y,r,c):
    shape('ellipse',c,x=x-r,y=y-r,w=r*2+1,h=r*2+1,filled=True)
def poly(c,*a):
    shape('polygon',c,points=list(zip(a[::2],a[1::2])),filled=True)
def line(c,*a):
    for i in range(0,len(a)-2,2):
        shape('line',c,x=a[i],y=a[i+1],x2=a[i+2],y2=a[i+3])
def gem(x,y,r,c):
    poly(c,x-r,y,x,y-r,x+r,y,x,y+r)
def star(x,y,r,c):
    poly(c,x-r,y,x-1,y-1,x,y-r,x+1,y-1,x+r,y,x+1,y+1,x,y+r,x-1,y+1)
def motif(kind,x,y,a,h):
    def bar(u,v,w,t,c): rect(x+u,y+v,w,t,c)
    def disk(u,v,r,c): disc(x+u,y+v,r,c)
    def points(*q): return [n+(x if j%2==0 else y) for j,n in enumerate(q)]
    def path(c,*q):line(c,*points(*q))
    def fill(c,*q):poly(c,*points(*q))
    if kind=='shield':
        for n,c in [(11,0),(10,h),(8,a),(6,1)]:
            fill(c,-n,-n+2,0,-n,n,-n+2,n-2,3,0,n+1,2-n,3)
        star(x,y,5,h)
    elif kind=='heart':
        for n,c in [(6,0),(5,a)]:
            disk(-5,-4,n,c);disk(5,-4,n,c)
            fill(c,-n-5,-3,n+5,-3,0,n+5)
        bar(-7,-7,4,2,h)
    elif kind in ['cross','tomb']:
        if kind=='tomb':
            disk(0,-3,10,3);bar(-10,-3,21,12,3);bar(-12,9,25,3,26)
        for n,c in [(4,0),(3,a),(2,h)]:
            bar(-n,-7-n,2*n+1,15+2*n,c);bar(-6-n,-2-n,13+2*n,2*n+1,c)
    elif kind=='eye':
        fill(h,-12,0,-5,-6,5,-6,12,0,5,6,-5,6)
        disk(0,0,6,a);disk(0,0,3,0);disk(-2,-2,1,20)
    elif kind=='flag':
        bar(-9,-11,2,23,7);gem(x-8,y-11,2,h)
        fill(a,-7,-9,2,-10,11,-7,6,-2,11,4,1,2,-7,4)
        star(x,y-4,5,h)
    elif kind in ['book','cards']:
        for u in [-10,1]:
            bar(u-1,-8,12,19,5);bar(u,-9,10,17,a);bar(u+1,-8,8,15,h)
            for v in [-5,-2,1,4]:bar(u+2,v,6,1,7)
        bar(0,-8,1,18,6)
        if kind=='cards':gem(x,y,7,5);gem(x,y,5,38);star(x,y,4,39)
    elif kind=='chest':
        bar(-12,-7,25,17,5);bar(-10,-9,21,18,6);bar(-10,-8,21,4,16)
        for u in [-9,7]:bar(u,-9,3,18,a)
        bar(-12,-2,25,3,0);bar(-3,-3,7,7,h);bar(0,-1,1,3,5)
    elif kind=='coins':
        for u,v in [(-5,5),(-5,1),(-5,-3),(-5,-7),(4,7),(4,3)]:
            bar(u-6,v,14,4,6);bar(u-5,v,12,3,a);bar(u-5,v,12,1,h);bar(u-3,v,2,3,h)
    elif kind in ['flame','bolt']:
        if kind=='bolt':
            fill(a,0,-12,9,-12,2,-2,9,-2,-6,12,-2,2,-9,2)
            fill(h,2,-10,5,-10,-1,0,4,0,-4,8,0,1,-6,1)
        else:
            fill(a,-9,4,-9,-5,-5,-1,1,-13,4,-3,9,-6,9,4,3,11,-4,11)
            fill(h,-5,6,0,-5,2,4,5,0,5,7,0,11)
    elif kind=='anvil':
        fill(h,-12,-6,-5,-6,-5,-9,12,-9,12,-3,6,0,-6,0)
        fill(a,-5,0,7,0,4,5,10,8,10,10,-10,10,-10,8,-3,5)
        bar(-5,-8,16,2,20)
    elif kind=='boot':
        fill(a,-8,-11,3,-11,2,0,11,5,11,9,-9,9,-7,2)
        bar(-10,-11,15,4,h);bar(-9,8,21,2,h);bar(-6,-3,7,2,7)
    elif kind=='cup':
        for u in [-7,7]:disk(u,-4,5,h);disk(u,-4,3,0)
        disk(0,-3,7,a);bar(-7,-9,15,7,a);bar(-8,-10,17,2,h)
        bar(-1,1,3,8,a);bar(-7,8,15,3,h);bar(-5,-7,2,6,h)
    elif kind=='ice':
        for u,v in [(0,12),(10,6),(10,-6)]:
            path(h,-u,-v,u,v);gem(x+u*2//3,y+v*2//3,2,a);gem(x-u*2//3,y-v*2//3,2,a)
        gem(x,y,5,a);gem(x,y,3,h)
    elif kind=='swirl':
        for i in range(3):
            for t in range(24):
                theta=i*2.094+t/9
                disk(round(math.cos(theta)*(11-t/3)),round(math.sin(theta)*(11-t/3)),1,h if t>12 else a)
        disk(0,0,2,h)
    elif kind=='people':
        for u,v in [(-7,-2),(7,-2),(0,1)]:
            disk(u,v-5,4,0);disk(u,v-5,3,h)
            disk(u,v+5,5,0);disk(u,v+5,4,a);bar(u-4,v+5,9,4,a)
    elif kind=='helm':
        disk(0,-2,10,3);bar(-10,-2,21,9,26);bar(-9,-3,19,3,0)
        bar(-1,-12,3,23,h);bar(-10,-5,21,2,a)
        for u in [-7,-4,4,7]:bar(u,2,1,4,0)
    elif kind=='bat':
        for s in (-1,1):
            fill(a,0,0,s*7,-7,s*12,-8,s*10,3,s*6,2,s*4,7,0,4)
        disk(0,0,4,0);bar(-2,-1,1,2,h);bar(1,-1,1,2,h)
    elif kind=='target':
        for n,c in [(11,0),(10,7),(9,h),(7,a),(5,h),(3,a)]:disk(0,0,n,c)
    elif kind=='gem':
        fill(a,-11,-4,-6,-10,6,-10,11,-4,0,11)
        fill(h,-11,-4,-6,-10,2,-10,-4,-4,0,10)
        path(0,-11,-4,11,-4,5,-10,2,-4,0,9)
    else:
        raise ValueError(kind)

def insignia(key):
    # Отдельные силуэты для значков, которые видны при размере 32×32.
    if key == 'appraiser':
        rect(14,5,4,21,7); rect(15,4,2,21,18)
        rect(9,25,14,3,7); rect(11,24,10,2,9)
        rect(4,7,24,2,8); rect(5,7,22,1,20)
        gem(16,6,4,7); gem(16,5,2,20)
        for x in (6,25):
            line(9,x-5,18,x,9,x+5,18)
            poly(8,x-6,18,x+6,18,x+3,22,x-3,22)
            rect(x-6,17,13,2,20)
    elif key == 'forge':
        poly(3,2,15,12,15,12,13,29,13,28,20,20,22,19,25,25,27,25,29,7,29,7,27,13,25,12,21,6,20)
        rect(12,13,17,3,35); rect(2,15,10,2,26)
        line(26,9,27,14,24,14,21); rect(7,27,18,1,26)
        poly(6,13,5,15,2,28,9,26,12); line(18,15,3,27,9)
        poly(26,6,9,11,0,18,3,12,12); line(35,6,9,11,0,15,2)
        rect(4,14,10,2,12); star(5,9,3,41); rect(1,12,2,1,20)
    elif key == 'guarantee':
        rect(4,5,22,20,7); rect(6,6,18,17,9)
        rect(2,3,26,5,18); rect(3,4,23,2,20)
        rect(2,21,20,5,18); rect(3,22,16,2,20)
        for y in (10,13,16):rect(8,y,10 if y<15 else 6,1,7)
        poly(19,18,21,26,20,29,30,24,28,21,31)
        disc(22,20,7,5); disc(22,20,6,11); disc(22,20,4,19)
        line(20,19,20,21,22,25,18); line(18,19,21,21,23,25,19)
    elif key == 'extra_muster':
        disc(12,13,10,3); disc(11,12,8,26); rect(3,13,19,11,3)
        rect(5,15,13,10,26); rect(2,12,20,4,0)
        rect(10,3,4,24,7); rect(11,3,2,24,18)
        rect(2,10,20,2,9)
        for x in (5,8,15,18):rect(x,18,1,5,0)
        for n,c in [(4,0),(2,31),(1,34)]:
            rect(24-n,14,2*n+1,15,c);rect(17,21-n,15,2*n+1,c)
    elif key == 'column_redraw':
        # Повозка с мешками снабжения.
        for x,y in [(15,10),(8,13),(22,13)]:
            disc(x,y,5,7);disc(x-1,y,4,18)
            rect(x-2,y-6,5,2,6);rect(x-1,y-8,3,2,9)
        rect(2,13,26,9,6);rect(2,13,26,2,18);rect(3,17,24,2,16)
        rect(25,20,7,2,8)
        for x in (7,22):
            rect(x-1,13,3,9,4)
            disc(x,24,6,0);disc(x,24,5,8);disc(x,24,3,5);disc(x,24,1,9)
    elif key == 'spell_slots':
        rect(8,14,16,15,3);rect(10,14,9,15,26)
        poly(38,4,15,15,1,27,15);poly(39,5,14,15,1,12,14)
        rect(5,14,22,2,7);rect(6,14,20,1,20)
        disc(15,21,4,1);rect(11,21,9,8,1)
        disc(15,21,2,39);rect(13,21,5,7,39);rect(14,21,2,7,20)
        rect(6,28,20,2,9);star(25,5,4,39);star(4,9,3,20)
    elif key == 'trophies':
        # Рогатый череп на деревянной дощечке.
        poly(6,5,5,26,5,26,23,16,31,5,23)
        poly(5,7,7,24,7,24,22,16,28,7,22)
        for x,s in [(10,-1),(21,1)]:
            poly(18,x,11,x+s*6,7,x+s*9,1,x+s*9,10,x+s*5,15,x,16)
            line(20,x+s*8,4,x+s*7,9,x+s*3,11)
        disc(15,14,8,18);disc(15,13,7,9);rect(11,17,9,8,9)
        for x in (11,19):disc(x,15,2,21)
        gem(15,19,2,5);rect(13,22,1,3,7);rect(17,22,1,3,7)
    elif key == 'attack_speed_pct':
        for y,c in [(3,26),(8,35),(13,9)]:
            line(c,1,y+4,7,y,14,y-1,19,y)
            rect(8,y,6,1,c)
        poly(26,9,20,23,4,30,1,28,9,13,23)
        poly(35,9,20,23,4,30,1,12,21)
        line(2,13,20,25,8)
        for i in range(4):line(6,2+i,27,10+i,19)
        line(18,3,28,11,20)
        poly(8,4,16,7,15,18,26,17,29)
        line(20,5,16,17,28);gem(4,28,3,8)
    elif key == 'speed_pct':
        poly(16,10,4,26,4,22,17,23,20,30,23,30,27,11,27,11,19,14,16)
        rect(10,3,17,5,7);rect(11,4,15,2,18)
        rect(10,26,21,3,5);rect(11,26,19,1,18)
        line(6,22,9,18,18,21,22);rect(18,11,5,2,9)
        for y,w,c in [(15,10,26),(10,13,35),(4,16,20)]:
            poly(c,16-w,y,16,y+5,15,y+10,6,y+6)
        disc(15,17,3,7);disc(15,17,2,18)
    elif key == 'army':
        rect(10,3,2,21,7);gem(11,2,2,20)
        poly(19,12,4,19,3,28,5,24,9,28,13,19,11,12,13)
        poly(11,12,4,19,3,27,5,22,8,26,11,18,9,12,11)
        line(18,12,4,19,3,27,5);gem(17,7,2,20)
        for x,y,c in [(7,13,3),(24,13,3),(15,16,28)]:
            for n,k in [(7,0),(6,18),(5,c)]:
                poly(k,x-n,y+6-n,x,y+4-n,x+n,y+6-n,x+n-1,y+9,x,y+8+n,x-n+1,y+9)
            line(1,x,y+1,x,y+11);gem(x,y+6,2,9)
    elif key == 'wave':
        # Сигнальный рог предупреждает о приближении волны.
        poly(7,2,22,10,21,15,16,16,6,29,15,23,23,15,26,4,25)
        poly(9,3,23,13,20,18,10,24,16,18,22,11,24)
        line(20,5,22,12,20,16,14)
        poly(8,14,7,16,4,30,14,28,18)
        line(20,15,6,29,16);rect(1,20,4,7,8)
        line(6,9,21,10,25);line(7,13,19,16,24)
        line(41,21,5,22,1);line(41,25,7,29,3);line(41,28,10,31,9)
    else:
        return False
    return True

# Один рисунок на каждую запись справочника.
badges=recipe('badges',32,32)
for group,keys,motifs in [
    ('meta',sorted(data['meta']['upgrades']),'eye target shield cross helm boot people anvil coins gem heart shield gem book chest tomb cards cup chest'),
    ('stat',sorted(data['loot']['affixes']),'shield bolt flame cross heart gem chest target coins boot'),
    ('resource',['gold','treasury','experience','army','wave'],'coins chest book people flag')]:
    for idx,(key,kind) in enumerate(zip(keys,motifs.split(),strict=True)):
        frame(badges,group+'_'+key)
        a,h={'heart':(11,29),'cross':(31,34),'flame':(25,12),'gem':(38,39),'shield':(28,35),'target':(11,9),'book':(7,9),'boot':(6,18)}.get(kind,(8,20))
        if insignia(key):
            continue
        if key=='insurance':a,h=31,34
        if key=='reliquary':a,h=38,39
        motif(kind,15,15,a,h)
        if key=='insurance':
            rect(14,10,3,11,34);rect(10,14,11,3,34)
        if key=='reliquary':gem(15,15,4,39)
        if key=='war_chest':rect(10,9,10,2,18)
        if group=='meta':star(26,25,4,18)
for rank,key in enumerate(['gray','green','blue','purple','orange']):
    frame(badges,'rarity_'+key)
    motif('gem',15,13,*[(3,26),(31,33),(40,35),(38,39),(25,41)][rank])
    for i in range(rank+1):gem(15-3*rank+6*i,28,2,18)
export('badges',badges,8)
spells=recipe('spells',84,116)
themes={
    'armor':('shield',28,35),'burst':('flame',11,20),'crit':('cards',11,29),
    'dome':('shield',31,34),'fire_wall':('flame',25,41),'freeze_all':('ice',40,35),
    'gravity':('swirl',38,39),'haste':('boot',8,20),'healing':('heart',31,34),
    'ice':('ice',28,35),'lightning':('bolt',40,20),'loot_boost':('chest',8,20),
    'poison':('swirl',31,34),'polymorph':('bat',38,39),'rage':('flag',11,41),
    'revive':('tomb',8,20),'shuffle':('swirl',28,35),'summon':('people',7,20),
    'summon_lancer':('helm',7,18),'xp':('book',7,20)}
base=cards['frames'][0]['ops']
for key in sorted(data['spells']):
    frame(spells,key)
    if key in ['heal_area','meteor','wall']:
        ops.extend(cards['frames'][['heal_area','meteor','wall'].index(key)]['ops'])
        continue
    kind,_,suffix=key.rpartition('_')
    group=kind if suffix.isdigit() else key
    glyph,a,h=themes[group]
    ops.extend(deepcopy(base[:10]))
    for op in ops[8:]:op['color']='p13'
    for radius,c in [(24,1),(21,a),(20,13)]:
        disc(42,34,radius,c)
    for n in range(12):
        t=n*math.pi/6
        gem(42+round(17*math.cos(t)),34+round(17*math.sin(t)),1,h if n%3==0 else a)
    if group=='ice':
        for x in [24,42,60]:
            poly(35,x-4,38,x,22,x+4,38,x,46)
            poly(40,x,22,x,46,x+4,38)
    elif group=='fire_wall':
        for x in (24,42,60):motif(glyph,x,36,a,h)
    else:
        motif(glyph,42,34,a,h)
    if group=='burst':
        for i in range(8):
            t=i*math.pi/4
            line(h,42+round(14*math.cos(t)),34+round(14*math.sin(t)),42+round(23*math.cos(t)),34+round(23*math.sin(t)))
    if suffix.isdigit():
        count=sorted([s for s in data['spells'] if s.startswith(group+'_') and s.split('_')[-1].isdigit()]).index(key)+1
        for n in range(count):
            x=42-5*(count-1)+10*n
            gem(x,54,4,0);gem(x,54,3,8);gem(x,53,1,20)
    ops.extend(base[-41:])
frame(spells,'locked')
ops.extend(cards['frames'][3]['ops'])
frame(spells,'empty')
ops.extend(cards['frames'][3]['ops'][:6])
rect(40,40,4,26,2)
rect(29,51,26,4,2)
export('spells',spells,8)

panel=recipe('panels',48,48)
for title,c in [('oak',15),('slate',13),('iron',17)]:
    frame(panel,title)
    for a,i in enumerate([0,5,7,5,0,c]):rect(a,a,48-2*a,48-2*a,i)
    if title=='oak':
        for y in range(6,43,4):
            line(5,5,y,17,y,23,y+1,42,y+1)
            line(6,5,y+1,14,y+1,20,y+2,42,y+2)
    for x in (5,42):
        for y in (5,42):
            disc(x,y,4,5);disc(x,y,3,7 if title!='iron' else 3)
            rect(x-1,y-2,2,2,18 if title!='iron' else 35)
export('panels',panel,3)
(root/'src/ui/strongholds/atlas.gd').write_text('# Генерируется tools/strongholds/build.py\nextends RefCounted\n\nconst SHEETS := '+json.dumps(catalog,indent='\t')+'\n')
