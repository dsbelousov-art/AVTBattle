"""Build the Chaos orc animation sets with Pixelbolt."""
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
CLI = os.getenv('PIXELBOLT', str(Path.home() / 'Applications/PixelboltStudio/pixelbolt'))
PALETTE = dict(zip("ksglmwhdbrRoyuvtjaq", [
    '#100e1c','#214238','#50874a','#a7d56b','#7786a2','#fff1bb','#c1ccdb',
    '#36374e','#81432c','#a52b46','#ed4840','#ff9746','#ffdb71','#884623',
    '#e59339','#218684','#58edbe','#573126','#231d32']))
ROLES = ['warrior','iron','bow','shaman','fire','ice','rider']

# Hand-drawn three-quarter heads, anchored at the back of the jaw.
PALETTE.update(f='#425531', n='#222e28', c='#bb9061', z='#81933f',
               L='#b2bc61', E='#ff962f', W='#e4d3a2', D='#475567')
HEADS = {
'warrior': """
....fzzzzzz..
...fzLLLrrzf.
...fzzzrRzzzf
z..fkkrrzzfkk
.fzzkEEkkfkE.
..ffzrfkzLzzf
..osfrzffnfnf
..asfWfkkcckW
....nfWkknkWc
.....ffzzzzzf
.............""",
'iron': """
h...........h
mh..DhhhhD.hm
.DhmhmDmmhhD.
.ddmDDmDmmmd.
..dDDDDmDDDD.
..dmhhmmmhhm.
..dmdkkkmDkkk
..dmdkEEkDkEk
..dmdffkzzzzf
..dddfzzfnfnf
...ddmWkkckkW
....dDcWhmhWc
......dDmDD..""",
'rider': """
......zzzz...
....gzLLLzf..
...fgzLLLLzg.
..fffgzzgggff
zz.ffkkffgfkk
.fgfkEEkkfkE.
..oyfffgzLzzf
..cofWgfnfnfW
...nfckkkckkc
....nfgzzzzzf
.....sffffsn.""",
'bow': """
......zzzz...
.....zLLzzzf.
g...fgzzzzzzf
.fgffkkzzffkk
..gttkEykfkE.
..otsjtkgLzzf
..c.sfjtfnfnf
.....fWfkkkkW
......fczzzf.
.......nffs..""",
'shaman': """
.W..........W
.cW..WWW...Wc
..cWWWccWWWc.
...WckWWkcW..
...cWWttWWc..
.z..cWjjWcf..
..ffzcttczf..
..tfskkkzfkk.
..ocskEEkfEk.
..j.fffkzLzzf
....sffzfnfnf
....nfWkkcckW
......cWzzfWc
.......ffff.."""
}
BODY = """
..ggggggg
.glggsgllg
gggsssggggg
sssbbygsggs
.agaabygss
.aabbabysg
.rRrrrraa
.ddmyyddd
.aaayyabb
.rrrRrrra
.r.rRrr.r"""
PLATE = """
..mmmmmmmhmm
.mhhdmhmdmmhd
hmmddmdmdmmmd
mdmdmhyhmdmdd
dddmmyoymdddm
.dmmddy dmmdd
..ddmmhmmddm
..aabbyybbaa
..mmddyyddmm
.ddmmddmdmmdd
.ddddmdddmdmd"""
STAFF = """
w.....w
h..j..h
.hwjjwh
.thwjht
..tjt..
.oyyyo.
..aba..
..brRrr
...a..R"""

PALETTE.update(B='#233865', I='#367db5', F='#63d4ff', H='#dbffff', P='#671d28')
ELEMENTS = {
    'fire': ('uvtj','PrRo', """
....R...o...
.R..oR.Ry..R
.oRroyRoy.Ro
.royryoyrroo
..drryyrrdd.
..ddoyyodd..""", """
...o...
..oR.R.
.RoyRo.
RoyyyoR
.oywyo.
.doyod.
..dyd..
..ror..
..a.a.."""),
    'ice': ('uvtj','BIFH', """
.....H......
..H..HF...H.
..HF.FI..HF.
H.IFHFIFHFI.
FIIFHHHFFIIH
.BIBIFIIBIB.
..BBBHBBB...""", """
...H...
..HHF..
..HFF..
.HHFFI.
.HFFII.
..FII..
I..I..I
.FI.IF.
..BHB..""")
}

def mount(grid,path,x,y,phase,walk,fallen):
    if fallen:
        grid(-23,-8,"""
.........mmmmDDDDDDDD...........m...m
......mmmmhhmmDDDDmmmmm...hmhmhmhmmDm
....mmhhmmmmmDDDDDmmmhmhmmhmmmmmDDDmmmm
..mmmDDDDddddddDDmmDDmmhhmDmmhmmkDDmmmh
.mmDDddmmmmmmmmmDDddDmmmhhmmhhhhhmmhhhhhhhwwwmDkk
hmdddDDDDDDdddddDDDDDDDDDmmhhmmhhwwwwkkwkkkkwk
....mmmDDmm......dDmmmdmDmmhhhhmmmmhhhhhwwwwhh
.....ddddd.........dddddddddddDDDDdddddd""")
        return
    # Anchor the brush at the rump. Only the free end swings on the trot.
    swing=[0,0,1,1,0,0,-1,-1][phase] if walk else 0
    grid(x-26,y+1,"""
...........mmmhm
.........mmhhmmmD
........mhhmmmDDD
......mmhmmmDDdd
.....mmhmmmmDDd
....mhhmmmDmDd
...mhhmmmmmDDd
...mhmmmmDDd
..mhmhmmDDd
..mmmmDmDd
..mmmDDDd""")
    grid(x-26+swing,y+11,"""
..mmmDDDd
..mmDDdd
..DmDDd
..dDDd
.dddd
.qdd
..q""")
    # Diagonal pairs trot together. A planted paw travels at constant speed.
    for side in (-1,1):
        for front in (False,True):
            step=(phase+(4 if (side==1)==front else 0))%8
            stride=[6,3,0,-3,-6,-5,-1,4][step] if walk else (side*2 if front else -side*2)
            lift=[0,0,0,0,0,3,5,3][step] if walk else 0
            root=x+(10 if front else -11)
            foot=root+stride+(0 if front else -2)
            if front:
                elbow=root-2+stride//3
                wrist=foot+([0,0,0,0,0,1,3,1][step] if walk else 0)
                joints=[(root,y+5),(elbow,y+11),(wrist,-5-lift),(foot,-2-lift)]
            else:
                knee=root+3+stride//2
                hock=root-3+round(stride*.75)
                joints=[(root,y+4),(knee,y+10),(hock,-6-lift//2),(foot,-2-lift)]
            for offset,tone in enumerate('dDmh' if side==1 else 'qqd'):
                path(tone,*[(u+offset,v) for u,v in joints])
            for offset,tone in enumerate('dDDmmmD' if side==1 else 'qqddd'):
                path(tone,(root-2+offset,y+4),(joints[1][0]-1+offset,y+10))
            grid(foot,-3-lift,'Dmmh..\nDmmhhm\ndDmhmh' if side==1 else 'qdd..\nddDDD\nqdddd')
    grid(x-14,y-1,"""
.....mmmmmmmmDDDDDDDDmmmmhmhm
...mmhhmmmmDDDDDDDDmmmmhmhmhm
..mhhmmmDDdaaaaabbbaDmmhmhmhm
.mhmmmmDDabrrrrrrrRraDmmhmhmm
.mmmDDDddbrRrryyyrrrbaDmmmmhm
mhmDDDddabrrroyoyorrrbDmmmmhm
mmDDmmDddbrrrroyoorrbdDDmmmmm
mDDmDDdddabrrrroyrrbadDDmDmmm
DDmDDdddqqabrrrorrrbddDdDDmmm
dDDdDdd....abrryrrbd.ddDddDmm
dDddd.......abbobb....dddddD.
.ddd..........aa.......ddd...""")
    # Raised ruff and tapered muzzle.
    grid(x+5,y-10,"""
........h.......D
........hm.....mD
........hDm...mDD
......m.mddmhmDdD
.....hhmmDmmmmmDm
....mhhmmmmmDmmmm
...mhhmmDmmDDkkkDm
..mhmmDDmmmDmkyEDmm
.mhhmDDmhhmmDmmDmmmhm.Dmk
hhmmDDmhhhmhhmmhhhhhhhmkk
.mmDDmhhmhwwhhwwwwwwwwwk
mmDDmmmhhmhwwwkkwkkkkwk
.mDmmhhmmhhwwwhhhhhhhm
mDDmhhmmhhwwhhmmm
.DmmhmDmhwhhmD
..DmDDmhhwhmD
.mDmmhhwhhmD
..DDmhwhhmD
...DmhwhmD
...DmhhmD
....DhmD
....DmD""")
    path('a',(x,y-4),(x+6,y),(x+10,y+6),(x+14,y+8))
    path('b',(x,y-5),(x+6,y-1),(x+10,y+5),(x+14,y+7))
    grid(x+8,y+3,'..y..\n.oyo.\nyoryy\n.oyo.\n..y..')

def pose(role, action, i, origin=(50,60)):
    fire=role=='fire'
    element=ELEMENTS.get(role)
    if element:
        role='shaman'
    ops=[]
    def grid(x,y,art):
        rows=art.strip('\n').replace(' ','.').splitlines()
        if element:
            rows=[row.translate(str.maketrans(element[0],element[1])) for row in rows]
        width=max(map(len,rows))
        ops.append(dict(op='grid',x=origin[0]+x,y=origin[1]+y,rows=[r.ljust(width,'.') for r in rows]))
    def path(color,*points):
        for (x,y),(u,v) in zip(points,points[1:]):
            ops.append(dict(op='line',color=color,x=origin[0]+x,y=origin[1]+y,x2=origin[0]+u,y2=origin[1]+v))
    def limb(x,y,u,v,c):
        for dx,dy,tone in [(0,1,'k'),(0,0,'s'),(0,-1,c)]:
            path(tone,(x+dx,y+dy),(u+dx,v+dy))
    walk=action=='walk'
    dying=action=='death'
    heavy=role=='iron'
    riding=role=='rider'
    attacking=action.startswith('attack') or action.startswith('heal')
    a=i if attacking else 0
    swing=[0,-1,-2,3,4,1,0][a]
    recoil=[-2,-3,-1,0][i] if action=='hurt' else 0
    x=recoil+swing//2
    bob = int((walk and i%4 in [1,2]) or (action=='idle' and i in [2,3,4]))
    y=-13+bob-int(heavy)+int(action=='block')+int(a in [3,4])
    if dying:
        x=-min(i,4)
        y+=[0,-1,2,5,8,10,11,11][i]
    if riding:
        mount(grid,path,recoil,-19+bob+(min(i,3)*3 if dying else 0),i,walk,dying and i>=4)
        y-=15
        x-=2
    if dying and i>=4:
        grid(-11,-5,"..gggggg..\n.gglgggggg..mmd..\n.gggkkggssrdmmdmaaddd\n.sgggwwwsaaryydmaabbd\n..ssgggsaarraadddddddd")
        if heavy:
            grid(-13,-6,'..hhmmm..\n.hmmmmdmd\ndmmddddm..yyyoo\ndmddd..oomhdmdmo')
            grid(5,-7,'m...hmh.\n.mddmmhh\nbbyyydmh\n.mddmmhh\nm...hmh.')
        if riding:
            grid(-16,-8,'..fgzzg.\n.rgggggs\n.sgggwww')
            path('h',(1,-4),(17,-4))
            path('m',(1,-3),(15,-3))
            path('y',(3,-6),(3,-1))
        if role=='warrior':
            path('b',(-10,-2),(10,-2))
            grid(9,-3,'hh..\nmmhh\ndd..')
        if role=='bow':
            path('o',(-9,-2),(-5,-4),(6,-4),(10,-2))
        if role=='shaman':
            grid(-3,-5,'..uvvuuuuuu\n.uvuuuuuuuuu\nutjtutjtutjtu')
            path('b',(-5,-1),(10,-2))
            grid(8,-4,'wh.hw\n.hjht\n..t..')
        if i<7:
            for n in [-1,1]:
                path('m',(n*(8+i),3-i),(n*(10+i),3-i))
        return ops
    for side in ([] if riding else [1,-1]):
        phase=(i+(4 if side==1 else 0))%8
        stride=[3,2,0,-2,-3,-2,0,2][phase] if walk else 0
        lift=[0,0,0,0,0,1,3,2][phase] if walk else 0
        if role=='shaman':
            foot=side*2+round(stride*0.8)
            path('q',(x+side*2,y+7),(foot,-2-lift))
            path('a',(x+side*2-1,y+7),(foot-1,-2-lift))
            grid(foot-2,-4-lift,'aab.\nabv.\nabbv\nqaaa')
            continue
        foot=side*3+stride
        limb(x+2*side,y+8,foot,-2-lift,'b')
        grid(foot-2,-4-lift,'aaba.\ndmmd.\nabbba\nqaaaq')
    if role=='bow':
        for n in range(3):
            path('b',(-3+x,y+4),(-10+x+n*2,y-6-n))
            grid(-11+x+n*2,y-7-n,'h.m\n.hh\n..m')
        grid(x-8,y-2,'byyb\nabbb\naabb\naaba\naaba\n.aa.')
    if role=='shaman':
        grid(x-5,y-1,"""
..ggggggg
.glggsgllg
gggsssggggg
sssbbygsggs
.agaabygss
.aabbabysg
..aayyaa.
..uvtjuuu.
.uvvqquvvu
.uvuq.quvu
utttq.qttt""")
    else:
        grid(x-(6 if heavy else 5),y-1,PLATE if heavy else BODY)
    if riding:
        grid(x-3,y+7,'mhmmd\ndmmd.\n.aba.\n.aya.\n.bbbb\n.dddd')
    head=HEADS[role].strip()
    if element:
        head=element[2].strip()+'\n'+'\n'.join(head.splitlines()[6:])
    hx=x+int(a in [3,4])
    grid(hx-6,y+1-len(head.splitlines()),head)
    if role=='warrior':
        grid(x-9,y-3,'..h..w...\n..mh.hw..\n.hhmmmmh.\nhmmddmmdm\nmdmdmdmdd\nddydydd..')
    if role=='bow':
        bx=x+11+int(a in [2,3])
        by=y+2+int(not attacking)
        pull=[3,0,-3,8,7,3,3][a]
        limb(x+2,y+2,bx,by,'g')
        for d,c in [(0,'b'),(1,'y')]:
            path(c,(bx-3+d,by-9),(bx+d,by-7),(bx+2+d,by-2),(bx+2+d,by+2),(bx+d,by+7),(bx-3+d,by+9))
        path('m',(bx-3,by-8),(x+pull,by),(bx-3,by+8))
        if a<3:
            path('o',(x+pull,by),(x+pull+17,by))
            grid(x+pull+16,by-1,'h..\nhwh\nh..')
        grip=x+pull if a!=3 else x-4
        limb(x-4,y+2,grip,by+1,'g')
        grid(grip-1,by,'llg\nggs\naa.')
    elif role=='shaman':
        sx=x+11+swing
        sy=y-10-[0,2,4,5,4,1,0][a]
        path('a',(sx-1,-2),(sx-1,sy+5))
        path('o',(sx,-2),(sx,sy+5))
        heal=action.startswith('heal')
        color='j' if heal else 'o'
        if element:
            color='o' if fire else 'F'
            grid(sx-3,sy,element[3])
            if not dying:
                grid(sx-2+i%4,sy-1-i%3,color)
            if attacking and not heal and a in (2,3,4):
                if fire:
                    grid(sx+2,sy,'..R...R.\n.Ro.Ro..\nRoyooyoR\n.oywwyooR\n..RooRR.')
                else:
                    grid(sx+2,sy,'..F...H..\n...HHFF..\n.FHHHHHFFI\n..FIFFI..\n.F..H....')
        else:
            grid(sx-3,sy,STAFF if heal or not attacking else STAFF.replace('j','o').replace('t','r'))
        limb(x+3,y+3,sx,y+2,'g')
        limb(x-4,y+2,x+1,y+5-swing,'l')
        grid(x-6,y,'vvuu\nuvvu\nquu.\nqtj.')
        grid(x-3,y+1,'y...y\n.yty.\n.tjt.\n..t..')
        if a in [1,2,3,4,5]:
            if heal and element:
                grid(sx-2,sy-3,'..H..\n..H..\nHHwHH\n..H..\n..H..')
                color='j'
            for n in range(5):
                angle=n*math.tau/5+a*.55
                px=sx+round(math.cos(angle)*(a+3))
                py=sy+3+round(math.sin(angle)*(a+3))
                grid(px-1,py-1,'.@.\n@w@\n.@.'.replace('@',color) if n%2 else color)
    elif role=='warrior':
        # The shaft pivots between the two hands for the parry.
        blocking=action=='block'
        tilt=[-4,-2,0,0,1,-2,-4][a]
        if blocking:
            tilt=[-5,-8,-8,-5][i]
        u=x+3+swing*2+(3 if blocking else 0)
        v=y+3-(3 if blocking else 0)
        for offset,c in [(-1,'b'),(0,'o'),(1,'a')]:
            path(c,(u-11,v-tilt+offset),(u+11,v+tilt+offset))
        grid(u+10,v+tilt-2,'..hh...\n.ohhhh.\noymmmhh\n.oddm..\n..d....')
        grid(u+7,v+round(tilt*.7),'Rrr.\n.rRr\n..r.')
        for side in [1,-1]:
            gx=u+side*4
            gy=v+round(tilt*side*4/11)
            limb(x+side*4,y+2,gx,gy,'g')
            grid(gx-1,gy-1,'llg\nggs\naaa')
        if blocking and i in [1,2]:
            grid(x+12,y-7,'.y..y..\n..ww..y\n.y..y..')
    elif riding:
        # Reins in the left hand, sabre in the right.
        grid(x-7,y-1,'.bbbybb.\nbbbayabb\naaybybya\n.aaaaba.')
        limb(x-4,y+2,x+2,y+5,'g')
        grid(x+1,y+4,'llg\nggs')
        u=x+8+[0,-2,-3,3,7,3][a]
        v=y+1-[0,2,5,4,1,0][a]
        angle=math.radians([32,-5,-55,49,92,68][a])
        def sword(dx,dy):
            return (u+round(dx*math.cos(angle)+dy*math.sin(angle)),v+round(dx*math.sin(angle)-dy*math.cos(angle)))
        limb(x+3,y+2,u,v,'g')
        path('b',sword(0,-3),sword(0,3))
        for d,c in [(-1,'D'),(0,'m'),(1,'h'),(2,'w')]:
            path(c,sword(d,3),sword(d,16-abs(d)),sword(0,18))
        path('y',sword(-3,3),sword(4,3))
        path('o',sword(-3,2),sword(4,2))
        grid(u-1,v-1,'llg\nggs\naaa')
    else:
        grid(x-8,y-2,'..h..w..\n.hmhhmh.\nhmmmdmmd\nmdmdmdmd\ndddddddd')
        u=x+7+swing
        v=y+3-min(a,2)
        angle=math.radians([20,-12,-58,48,94,67][a])
        if action=='block':
            angle=math.radians([12,3,3,12][i])
            u+=2
            v-=2
        def axe(dx,dy):
            return (u+round(dx*math.cos(angle)+dy*math.sin(angle)),v+round(dx*math.sin(angle)-dy*math.cos(angle)))
        def blade(color,points):
            coords=[axe(dx,dy) for dx,dy in points]
            ops.append(dict(op='polygon',color=color,filled=True,
                            points=[[origin[0]+px,origin[1]+py] for px,py in coords]))
        for d,c in [(-1,'a'),(0,'o'),(1,'b')]:
            path(c,axe(d,-6),axe(d,13))
        blade('d',[(-4,12),(1,12),(6,15),(8,12),(8,7),(5,4),(4,7),(1,9),(-4,9)])
        blade('m',[(1,11),(6,15),(7,10),(5,5),(4,8),(1,9)])
        blade('h',[(6,15),(8,12),(8,7),(5,4),(6,8),(6,12)])
        path('w',axe(6,15),axe(8,12),axe(8,8))
        blade('y',[(-1,12),(1,12),(1,9),(-1,9)])
        path('R',axe(0,11),axe(0,10))
        for side in [1,-1]:
            gx,gy=axe(0,side*3)
            limb(x+side*4,y+2,gx,gy,'m')
            grid(gx-1,gy-1,'hhm\nmmd\nddd')
    return ops

def frame(role,action,i,origin=(50,60)):
    ops=pose(role,action,i,origin)
    ops.append(dict(op='outline',color='k',position='outside',width=1))
    return ops

def build():
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)
        def run(name,w,h,frames,gif=False):
            recipe=dict(version=1,name=name,width=w,height=h,palette=PALETTE,frames=frames)
            src=folder/(name+'.json')
            src.write_text(json.dumps(recipe))
            if gif:
                subprocess.run([CLI,'gif',src,'--out',folder/'army.gif','--scale','5','--background','23192f'],check=True,stdout=subprocess.DEVNULL)
                shutil.copyfile(folder/'army.gif',ROOT/'docs/chaos/army.gif')
            else:
                subprocess.run([CLI,'render',src,'--out',folder/name,'--plain','--columns',str(len(frames))],check=True,stdout=subprocess.DEVNULL)
        for role in ROLES:
            directory=ROOT/'assets/tiny_rpg'/('chaos_'+role)
            directory.mkdir(exist_ok=True)
            actions=dict(idle=6,walk=8,attack01=6,hurt=4,death=8)
            if role in ('warrior','iron'):
                actions['block']=4
            if role=='shaman' or role in ELEMENTS:
                actions['heal']=7
            for action,count in actions.items():
                name=role+'_'+action
                run(name,100,100,[dict(name='f'+str(i),ops=frame(role,action,i)) for i in range(count)])
                shutil.copyfile(folder/name/(name+'.png'),directory/(action+'.png'))
        demo=[]
        for action,count,delay in [('idle',6,150),('walk',16,100),('attack01',12,100),('special',7,130),('hurt',4,100),('death',8,120)]:
            for i in range(count):
                ops=[]
                for n,role in enumerate(ROLES):
                    move=action
                    if action=='special':
                        move=['block','block','attack01','heal','heal','heal','attack01'][n]
                    period={'walk':8,'attack01':6,'block':4}.get(move,count)
                    ops.extend(pose(role,move,min(i,3) if move=="block" else i%period,(24+n*58,53)))
                ops.append(dict(op='outline',color='k',position='outside',width=1))
                demo.append(dict(name='f'+str(len(demo)),duration=delay,ops=ops))
        run('army',410,59,demo,True)

if __name__=='__main__':
    build()
