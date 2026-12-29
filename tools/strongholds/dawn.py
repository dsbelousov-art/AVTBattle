"""Campaign one. Draw at native resolution, bake with the same Pixelbolt outline as orcs."""
import json
import voevoda
import math
import shutil
import subprocess
import tempfile
from pathlib import Path
from orcs import CLI, ROOT, PALETTE

ROLES = ['swarmer','enemy_archer','armored','runner','bruiser','berserker','orc_king','priest_light']
PALETTE = dict(PALETTE, B='#203262', I='#315aab', F='#69b4ee', W='#fff9df',
               S='#ffcd94', T='#bf6851', V='#673559', L='#ad5480', X='#453758')
# Keep the existing units' palette keys intact on the shared preview sheet.
WOLF_KEYS = str.maketrans('DEVHBIFfgmhd','0123456789ix')
PALETTE.update({k.translate(WOLF_KEYS):v for k,v in voevoda.COLORS.items() if k!='k'})
HEAD = {
    'enemy_archer': """
...FFFFII..
..FIIBBIII.
.IIIIFIIIII
.IBBkkkkkkB
.IBkTSSSSS
.BBkTSSkSS
.BBIbTSSST
BBIIbbTTT
BIFFIBbbB""",
    'armored': """
...hhhhh
..hWWhhmm
.hWhhmmmdm
.hhhmmmmdm
mhhhhhhhhhmm
ddmmkkkkkkd
.dmTSSSkSS
.dmTSTSSST
..dbbTTTT""",
    'bruiser': """
..RRRooooR
.RRrrrRRoRr
Rrr..ryyyyr
r...hWhhhmm
...hWhhmmdmm
...hhhmmmydm
..oyyyyyyyyyy
..mdmmkkkkkk
..mdmhdkFFk
..mdmhmmmmh
...ddhhdmdm
....dmmmdm""",
    'swarmer': '''
.....yyo
....ywwyo
...yyooyyu
...bbbbbbb
.yyywwyyyyyo
oouuubSTSSSuu
..abTSSSkSS
..abbbTTTTST
...abbbWWb
.....abbb''',
    'priest_light': '''
.....W
....WyW
...WhyhW
..WhyyyhW
..WhyWyhW
..WhhyhhW
..WyyyyyW
..hmkkkkh
..hdkFFkdh
..hmhkkhmh
..mhhhWhhm
...mhhWhm
....mhWh''',
    'orc_king': """
.....W
.y...y...y
.yy.yWy.yy
.oyyyryyyo
.oyyRRRyyo
.WyyyyyyyyW
..hmmkkkkk
.hhhTSSSkSS
.hmhmTSSSST
.mmhhhhWWhh
.mdhWhhkkmh
..dmhWhhhm
...dmhhhm
....dmhm"""
}
PLATE = """
..myyyyyym..
.hWWWhhhmmmm
hWhhmhhhmhhd
hhmmmyyymhmd
mmdmoyWyoImd
.dmmmyyyImm
..dmmhhmmm
..aaaaaaaab
..bbbyWybbb
..BIIFyyIIB
.BIIFIIyIIBB
.Byyyyyyyyyo"""
BOSSES = ('bruiser','berserker','orc_king')
FORK = 'W..W..W\nh..h..h\nm..m..m\nm..m..m\n.mmmmm\n...h'+'\n...u\n...b'*9
SHIELD = """
.....yyyyy
..yyWWWhhhyyy
.yWhhhhhhhhmmy
yWhBBBBBBBBBmy
yhBIIFIIIFIBmy
yhBIIIFIFIIIBy
yhBIyIIWIIyIBy
yhBIIyWWWyIIBy
yhBIIWWWWWIIBy
yhByWWWyWWWyBy
yhBIIWWWWWIIBy
yhBIIyWWWyIIBy
yhBIyIIWIIyIBy
ymBIIIIWIIIIBo
.omBBIIWIIBmo
..oymmmWmmyo
....oyyyyo
......oo"""
SWORD = '....W\n...Wyy\n..WWhyh'+'\n..Whmyh'*12+'\nW.Whyyh.W\nyyyyyyyyy\n.ooWRWoo\n....y\n....a\n....b\n....a\n....y'
STAFF = '....W\n.y..y..y\n..yyWyy\n.yWFFFHy\nWyFFWFFyW\n.yHFFFHy\n..yyWyy\n...oyo'+'\n....u\n....b'*10
HAT = '....yyo\n...ywwyo\n..yyooyyu\n..bbbbbbb\nyyywwyyyyyo\nouuuuuuuuuuu'
CROWN = '....W\ny...y...y\nyy.yWy.yy\noyyyryyyo\noyyRRRyyo\nWyyyyyyyyW'
STAR = '..W\n..y\nWyWyW\n..y\n..W'
def pose(role, action, i, origin=(50,60)):
    if role == 'berserker':
        ops = voevoda.pose(action,i,origin)
        for op in ops:
            op['rows'] = [row.translate(WOLF_KEYS) for row in op['rows']]
        return ops
    pixels = {}
    def draw(x,y,art):
        for v,row in enumerate(art.strip('\n').splitlines()):
            for u,c in enumerate(row):
                if c != '.':
                    pixels[x+u,y+v] = c

    def line(x,y,u,v,colors):
        length=max(1,abs(u-x),abs(v-y))
        for t in range(length+1):
            for j,c in enumerate(colors):
                pixels[round(x+(u-x)*t/length),round(y+(v-y)*t/length)+j]=c

    def prop(art,x,y,angle,pivot):
        # Rotate only a rigid prop about its grip. Limbs are drawn to the grip.
        rows=art.splitlines()
        c,s=math.cos(math.radians(angle)),math.sin(math.radians(angle))
        for dy in range(-28,29):
            for dx in range(-28,29):
                v=round(dy*c-dx*s)+pivot[1]
                u=round(dx*c+dy*s)+pivot[0]
                if 0<=v<len(rows) and 0<=u<len(rows[v]) and rows[v][u]!='.':
                    pixels[x+dx,y+dy]=rows[v][u]

    def arc(x,y,r,start,end,color):
        for deg in range(start,end,3):
            t=math.radians(deg)
            draw(x+round(math.cos(t)*r),y+round(math.sin(t)*r),color)

    farmer,bow,guard,wolf,cap,_,king,priest=[role==r for r in ROLES]
    boss=role in BOSSES
    walk=action=='walk'
    death=action=='death'
    idle=action=='idle'
    slam=action=='aoe'
    cast=action in ('summon','enrage')
    a=i if action=='attack01' or slam else 0
    phase=i if walk else 0
    step=[0,2,4,2,0,-2,-4,-2][phase]
    breath=int(idle and i in (2,3,4))
    stride=step
    drop=[0,0,3,7,10,12,14,15][i] if death else 0
    x=[0,-2,-4,4,6,2,0][a]
    if bow or priest or king:
        x=x//2
    if death or action=='hurt':
        x=[0,-4,-5,-2,1,3,4,4][i] if death else [-3,-5,-2,0][i]
    y=-17-int(boss)*3+int(farmer)+drop
    if walk:
        y+=[0,-2,-1,1,0,-2,-1,1][phase] if farmer or wolf else [0,-1,0,1][phase%4]
    if a:
        y+=[0,2,-2,-1,2,1,0][a]
    if cast:
        y-=[0,1,2,3,3,1,0][i]

    # Separate landing poses, with the head, clothing and dropped gear at rest.
    if death and i>=5:
        rise=[0,1,0][i-5]
        if wolf:
            draw(-16,-7-rise,'hmm....hhmmmhmm....m\n.mmhhmmhdmmmmmmdm.hhm\n...dmmdmdmmddmmmhhmmm\n.....XXddmmhmmmdmkkkhhhk\n...dmmdXXddddmmdhhhhhWWk\n...dmhmWWdddmhmmdddkkkm\n...kkkWWkkkkkkkkkkk')
        elif king or priest:
            draw(-12,-5,'.......yyhmm\n....yyWhhhhmmmyo\n..oohhWmhhmmdmhyyo\n.yyhmmmdmmmmddmhmmyyyo\noooyyyyyoooyyyyyyyyyyyyo')
            for j in range(7):
                draw(-12+j*4,-8-(i-5)*5-(j*7)%9,'W' if i==7 else '.y\nyWy\n.y')
        else:
            draw(-13,-6-rise,'......mmmmmm...\n..mm.hhhmmmmmdmm\n.dmmhmmdddmmmhmmm\nabbbddBBIIIIBBmmmdmm\nabbuuaBBIIFIBBdmmmhhm\naaaaaaooyyyyyoddddddd')
            if farmer:
                draw(-9,-5-rise,'..wwwhhhbb\n.wwwhhbbbbw\n.whhbbwwwhh\nbbbaaabbbba\naaaaaaaaaa')
                draw(4,-5-rise,'bbbuuu\nbuTSSST\nbbTkktSS\nabbTTbb\n.aabbb')
            if bow:
                draw(2,-7-rise,'..FFFII\n.FFIIIII\n.IIIIBBBb\n.IBBTSSST\n.BBBTkkTT\n..Bbbbbbb')
            if cap:
                draw(-6,-14-rise,'..RRRoooRR\n.RrRRRrrRrr\nr..hWWhmmmr\n..hWhhhmmmm\n..yyyyyyyyyo\n..dmmkkkkkk\n..mdmhddmm\n..ddmhdmdm\n.yyyhmmddm\nyhhhhmmmdmy\noyyyoyyyyo')
            if guard:
                draw(3,-7-rise,'..hhhhh\n.hWWhhmm\nhWhhhmmmd\nhmmmmdmmd\ndddkkkkkd\n.dmhmhmd')
        if bow:
            draw(-11,-6-rise,'......FIIIIII\n....FFFIIIBBB\n..FFIIIBBBBII\n.FIIIBBBIIIIIB\nFBBBBBBIIIIIBBB')
        if i<7:
            for sign in (-1,1):
                draw(sign*(11+3*(i-5)),-4-rise*3,'..m\n.mhh\ndmmmd' if i==5 else 'm..h\n..d')
    else:
        if king or priest:
            # Pleated robe with a moving hem and a train.
            for j in range(18):
                width=4+j//4
                end=min(-1,y+4+j)
                line(x-width,end,x+width,end,'m' if priest else 'P')
                line(x-width+2,end,x+width-2,end,'h' if priest else 'r')
                line(x-1,end,x+2,end,'I' if priest else 'y')
            if king:
                for j in range(18):
                    edge=x-6-j+round(2*math.sin(phase*.78+j*.4))
                    line(edge,y+j,x-4,y+j,'P')
                    line(edge+1,y+j,edge+4,y+j,'R' if j<16 else 'y')
                if not death:
                    arc(x,y-5,11,0,360,'o')
                    for deg in range(0,360,30):
                        t=math.radians(deg+phase*2)
                        for radius in range(12,16 if deg%60==0 else 14):
                            draw(x+round(radius*math.cos(t)),y-5+round(radius*math.sin(t)),'y')
        else:
            for sign in (-1,1):
                # Feet pass each other, with a higher recovery step on the run.
                foot=sign*3+stride*sign
                lift=max(0,round((5 if wolf or farmer else 3)*sign*math.cos(phase*math.pi/4))) if walk else 0
                if death:
                    foot-=i*2
                if a and a in (3,4):
                    foot+=sign*3
                knee=foot//2+2+lift
                for off in (-1,0,1):
                    line(x+sign*3+off,y+8,knee+off,-6-lift,'mdX' if not farmer else 'uba')
                    line(knee+off,-6-lift,foot+off,-3-lift,'mdX')
                boot='dmmmd\ndhhmd\nabbbb\nabbuub\naaaaaa' if not wolf else 'Xmmm\nXmdm\ndXmm\nXXmmmW\nkkkWhW'
                draw(foot-2,-5-lift,boot)
        if wolf:
            y+=[0,2,3,-4,-2,1,0][a]
            x+=4 if a in (3,4) else 0
            line(x-6,y+5,x-14,y+9+stride+breath,'mmdX')
            line(x-14,y+9+stride+breath,x-19,y+5+stride+breath,'hmX')
            draw(x-9,y,'......hmmhm\n....hhhhhmmm\n..hmhmhmmmmdd\n.hhmmmmmmdmdmm\nhmmmmmdmdmmddh\nmmmdmmdmmddhhh\ndmdddmdddmhmhm\nddddddXXdmhhm\n.dXXdddXXmmm\n..dXXXddddd')
            draw(x+1,y-6,'m.....m\nhm....hm\nXLm..mXLm\n.Xhmhmhmm\nmmhhmmmmdm\n.mmmmkkkyy\nmdmhmdkymhhhk\n.dmmhhhhhWWkk\nddmhmWkkkrW\n..dmhmkkWW\n...dmhmhh')
            reach=[0,-2,-4,7,9,2,0][a]
            for side in (1,-1):
                u=x+side*6+reach+stride*side
                line(x+side*4,y+4,u,-7,'mmdX')
                draw(u-2,-8,'hmmm\nmmmdm\ndmmmhW\nddhWhW\n..W.W')
            if a in (3,4):
                for j in range(3):
                    line(x+10,-16+j*3,x+20,-10+j*3,'W')
        else:
            if bow or cap:
                for j in range(13):
                    edge=x-6-j//2+step//2
                    line(edge,y+j,x,y+j,'B')
                    line(edge+1,y+j,edge+3,y+j,'F' if j==12 else 'I')
            if bow:
                for j in range(3):
                    line(x-6-j*2,y-5+j,x-4,y+5,'u')
                    draw(x-7-j*2,y-7+j,'Wh\nhm\n.m')
            body=PLATE
            if bow:
                body=PLATE.translate(str.maketrans('Whmd','FFIB'))
            if farmer:
                body='..hWWWhhh\n.WWWhhhbbb\nWWWhhbbbhh\nWhhbbbhhmm\nhbbbhhhmmm\nbbbbbyybbb\naaaabooaaa\n.bbuubbba'
            if king:
                body=PLATE.translate(str.maketrans('hmdIB','youbR'))
            if priest:
                body='hWhhyyyyhhhW\n.WWhIyyIhWW\n.hWhIyyIhWh\n..WhIyyIhW\n..hhIWWIhh\n..myyWWyym\n..mhyWWyhm'
            draw(x-len(body.splitlines()[0])//2,y,body)
            head=HEAD[role].strip()
            if death and i>=2 and (farmer or king):
                head='..bbuubb\n.bbbbbbbb\n'+head.split('\n',6)[-1]
            draw(x-5+(i if death else 0),y-len(head.splitlines())+2+breath,head)
            if cap:
                draw(x-9,y-2,'..yyyyy\n.yWhhhmo\nyWhhmmmd\nyhhmmdmd\noyyyyyyo\n.ddmmmd')
            if king:
                draw(x-12,y-2,'W...W...WW\nhWhWhhhWhh\nhhhhmhmmhm\n.mhmhyWyym\n..mmyyRyy\n....myyy')
            if bow and not death:
                u=x+9+[0,1,3,4,4,1,0][a]
                pull=x+[2,0,-3,-5,9,5,0][a]
                line(x+3,y+3,u,y+3,'Ihm')
                for sign in (-1,1):
                    line(u,y+4,u-2,y+4+sign*6,'yu')
                    line(u-2,y+4+sign*6,u-6,y+4+sign*9,'yu')
                    line(u-6,y+4+sign*9,pull,y+4,'h')
                if a<4:
                    line(pull,y+4,17+pull,y+4,'w')
                    draw(16+pull,y+3,'h\nWW\nh')
                line(x-4,y+4,pull,y+4,'IBd')
                draw(pull-1,y+3,'SS\nST\nbb')
                if a==4:
                    line(u+4,y+4,u+14,y+4,'W')
            elif farmer and not death:
                u=x+[4,0,-2,9,10,6,4][a]
                v=y+6+step//2
                angle=[58,40,67,86,96,72,58][a]+step*2
                prop(FORK,u,v,angle,(3,14))
                for side in (-1,1):
                    hand=u+side*4
                    h=v-round(side*4*math.cos(math.radians(angle)))
                    line(x+side*4,y+2,hand,h,'Whm')
                    draw(hand-1,h-1,'SSS\nSTT\nbbb')
            elif guard and not death:
                u=x+10+[0,-2,-4,3,4,1,0][a]
                v=y+5+[0,-3,-6,0,3,1,0][a]
                line(x+4,y+4,u,v,'hmd')
                prop('...W\n..Whm\n..Whm\n..Whm\n..Whm\n..Whm\n..Whm\n..Whm\n.yyyyyo\n...b\n...a\n...b\n...o',u,v,[16,-12,-35,57,100,54,16][a]+step*3,(3,10))
                draw(u-2,v-1,'hhhm\nhmmd\ndmmd\n.dd')
                if a==3:
                    arc(u-3,v,14,-104,-20,'Wh')
                guard_x=5 if action=='block' and i in (1,2) else 0
                draw(x-9+guard_x,y+2,'..yyyyy\nyyhhhhhyy\nyhIIIIImy\nymIIWIIhy\nyBIyWyImy\nyIyWWWyIy\nyBIyWyIBy\nomIIWIImo\n.ymIIImy\n..oymyo\n....o')
            elif cap and not death:
                # The captain lunges behind the pavise, then drives its rim down.
                u=x+9+[0,-2,-3,6,6,2,0][a]
                v=y+6+step//2
                line(x+4,y+4,u,v,'hmd')
                prop('...W\n..Whm\n.Whhhm\n..hym\n.yyyyo'+'\n...b\n...u'*10,u,v,[22,12,35,86,92,55,22][a] if not slam else 15,(3,15))
                draw(u-2,v-1,'hhhm\nhmmd\ndmmd')
                shield_y=y+2+([0,-3,-8,0,0,-1,0][a] if slam else 0)
                draw(x-10+([0,0,1,8,7,3,0][a] if slam else 0),shield_y,SHIELD)
            elif (king or priest) and not death:
                u=x+13
                v=y+9
                line(x+4,y+4,u-3,y+4-a,'yhm')
                draw(u-5,y+3-a,'yyW\nWWy\nhhm')
                if priest:
                    prop(STAFF,u,v-4,[5,-8,-18,28,40,20,5][a]+step,(4,16))
                    if a in (2,3,4):
                        draw(u+a*3,y-12,STAR)
                        arc(u+a*3+2,y-10,a+1,0,360,'F')
                else:
                    angle=[12,-5,-26,65,103,52,12][a]
                    if slam:
                        angle=[12,42,128,180,180,105,12][a]
                        v-=[0,7,20,15,12,12,0][a]
                    prop(SWORD,u,v,angle,(4,20))
                    if a in (3,4) and not slam:
                        arc(u,v,22,-95 if a==3 else -30,-25 if a==3 else 10,'Wy')
    if slam and i in (3,4,5):
        for side in (-1,1):
            p=side*(i*6)
            line(0,-2,p,-2,'yW')
            for j in range(3):
                q=p-side*j*6
                line(q,-2,q+(0 if king else side*3),-4-(6-j)*(6-i)*(2 if king else 1),'Wy')
                if king:
                    draw(q-2,-6-(6-j)*(6-i)*2,STAR)
    if cast and i in (1,2,3,4,5):
        for j in range(5):
            draw(x-15+7*j,y-2-i*3+j%2*4,STAR if action=='summon' else '.R\nRo\nry')
    if death:
        # Loose equipment follows its own arc and rebounds after impact.
        if farmer:
            prop(FORK,9+i,-10+i,58+min(i,5)*6,(3,14))
            if i>=2:
                prop(HAT,-2*i,[-22,-24,-26,-21,-14,-4,-7,-4][i],i*32,(5,3))
        if bow:
            prop('u\nyu\n.yu\n..yu\n...yu\n...yu\n...yu\n...yu\n...yu\n..yu\n.yu\nyu\nu',11+i,min(-4,-13+i*2),min(90,16*i),(2,6))
        if cap:
            prop(SHIELD.strip(),-7-i//2,-9,[0,-6,9,16,24,28,30,35][i],(7,9))
            prop('..h\n.Whm\n..y'+'\n..b'*17,9+i,min(-2,-12+2*i),min(90,22+16*i),(2,10))
        if guard:
            prop( 'oyyyyo\nyIIIIy\nyIWWIy\nyIIIIy\n.oyyo',-6-i,min(-4,-11+i),min(i*14,81),(3,2))
        if king and i>=2:
            prop(CROWN,3*i,[-31,-31,-35,-26,-14,-4,-8,-4][i],i*26,(4,3))
        if priest:
            prop(STAFF,11+i,-12+min(i*2,9),min(90,16*i),(4,16))
    pixels={(u,v):c for (u,v),c in pixels.items() if v<0}
    left=min(u for u,v in pixels)
    top=min(v for u,v in pixels)
    right=max(u for u,v in pixels)
    bottom=max(v for u,v in pixels)
    rows=[''.join(pixels.get((u,v),'.') for u in range(left,right+1)) for v in range(top,bottom+1)]
    return [dict(op='grid',x=origin[0]+left,y=origin[1]+top,rows=rows)]


def frame(role,action,i,origin=(50,60)):
    ops=pose(role,action,i,origin)
    ops.append(dict(op='outline',color='k',position='outside',width=1))
    return ops

def build(only=None):
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)
        def run(name,w,h,frames,gif=False):
            recipe=dict(version=1,name=name,width=w,height=h,palette=PALETTE,frames=frames)
            src=folder/(name+'.json')
            src.write_text(json.dumps(recipe))
            if gif:
                subprocess.run([CLI,'gif',src,'--out',folder/(name+'.gif'),'--scale','4','--background','23192f'],check=True,stdout=subprocess.DEVNULL)
                shutil.copyfile(folder/(name+'.gif'),ROOT/'docs/chaos'/(name+'.gif'))
            else:
                subprocess.run([CLI,'render',src,'--out',folder/name,'--plain','--columns',str(len(frames))],check=True,stdout=subprocess.DEVNULL)
        for role in ([only] if only else ROLES):
            if role == 'berserker':
                # The full-size commander is built separately in commander/render.mm.
                continue
            directory=ROOT/'assets/tiny_rpg'/('dawn_'+role)
            directory.mkdir(exist_ok=True)
            actions=dict(idle=6,walk=8,attack01=6,hurt=4,death=8)
            if role == 'armored':
                actions['block']=4
            if role in BOSSES:
                actions['aoe']=7
            if role in BOSSES[1:]:
                actions.update(summon=7,enrage=7)
            for action,count in actions.items():
                name=role+'_'+action
                run(name,100,100,[dict(name='f'+str(i),ops=frame(role,action,i)) for i in range(count)])
                shutil.copyfile(folder/name/(name+'.png'),directory/(action+'.png'))
        demo=[]
        for action,count,delay in [('idle',6,150),('walk',16,100),('attack01',6,100),('aoe',7,100),('summon',7,100),('enrage',7,100),('hurt',4,100),('death',8,120)]:
            for i in range(count):
                ops=[]
                for n,role in enumerate(ROLES):
                    move=action
                    if action=='aoe' and role not in BOSSES:
                        move='block' if n==2 else 'attack01'
                    if action in ('summon','enrage') and role not in BOSSES[1:]:
                        move='idle'
                    period={'walk':8,'attack01':6,'idle':6}.get(move,count)
                    ops.extend(pose(role,move,min(i,3) if move=='block' else i%period,(34+n*70+min(2,max(0,n-4))*19,60)))
                ops.append(dict(op='outline',color='k',position='outside',width=1))
                demo.append(dict(name='f'+str(len(demo)),duration=delay,ops=ops))
        run('dawn',600,65,demo,True)

if __name__=='__main__':
    build()
