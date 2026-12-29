"""The wolf-mantled commander. Coordinates are relative to the soles."""
import math

COLORS = dict(
    A='#401d28', C='#782830', D='#b03a25', E='#e96128', G='#ffab48',
    J='#ffe0b0', K='#ef995b', N='#904339', O='#ac621d', Q='#eaa031',
    U='#ffdf77', V='#f7e7d0', Y='#d6b7a3', Z='#976f69', H='#fffbec',
    B='#1e2852', I='#294887', F='#477ac4', p='#422a35', e='#704131',
    f='#ac6338', g='#e8944d', m='#777792', h='#c2bfd0', d='#46435b',
    k='#1b1220')

HEAD = """
...........D..E
.....C..DEEEEEE...D
...CDEEEEEGGGEEEEDD
..CDEEGGGEEEDDEEEED.
.DDEGGEEEDDDDEDDDEED
CDEGEEEDCCCDDCCCCDDDD
CDEEDCCCKKSSSJJJJJKEE
.CDDCCCKKSSSSJJJJJJKE
CCDCNNNKSSTCCJJJJJCCC
.CCNKSKKKSSTCCCJJCCCK
.CCNSTNKKSJJJkkSSSkkS
..CNNKKKKSJJJkkSJJkkS
..CCDDCKKKSSSSSKJJJSS
..CCDDEEDDDDDDKKKKDDD
...CCDEEEGGEEEEDEEEEGED
...ACDDEEEDDDCCCCCDEEED
....ACDDDDCCAAAAAACDDD
....ACDDEEDCCCCCCCCDDA
.....ACDDEEDDDDDDDDDC
.....AACDDDEEEDDDEDC
......ACCDEEDCDDEDC
.......AAUQOCCCUQO
.........DDA..ADD"""
WOLF = """
....Z.........Y
...YVY..YVVY.YVY
..YVHVVVHHHHVVHVY
..VHYVVHHHHHHVVVVV
.YVYVVVHHHHVVVVYVVVY
.VVVHHHHVVVVVYVVVHVV
.VHHHVVYVYVVVYVVVVVYV
.YVYVYkkYVVYVVYVVYVVV
YVHVVYQkYVVVVVYYVVYYV
kkVVVVYYVVVVYYVYYVY.Y
kkVVVVVVVVYYYYVY.YV
.ZZYYVVVYZZYY.Y...Y
...pZZZZZY.Y"""
BOOT = """
..ppppp
.efffee
.eggffe
.eefeep
.pOQQOe
.efegffp
.efffeeep
ppppppppp"""
TORSO = """
...FFFFFIIIIIIBB
..FIFFFIIIIIBIIIB
.FIIIIIIBIBBBIIIBB
.IIIIBBBBIQIIIIIBB
.BBIIBBIQUUQIIIBBB
.BBBBBIIQHUQIIBBBB
..BIBBBBBOQBBBIIB
..ppppppppppppppp
.efffeeeQUUQeeffe
.eeeeeeOQppQOeeep
.pppppppQQQQppppp
.IFIIIIIBBOQIIFIBB
.FIIIBIIBBOQIIIFIB
IFIIBBIIBBOQIIIFIIB
IIIBBIIBBBOQIIIIBIB
BBBIIBBBBBOQIIIIBBB
OQQQQQQQO.OQQQQQQQO"""
AXE = """
................H
...............HH
....Q........hHHh
...UHQ....hhHHHhh
...OQOhhhhHHHhhhm
..hhmmmmmhhhhhmmd
..hmdmdQmmmmmmhmd
.hhmmdQUQddQdmhmd
hhmmQQQHUQQQdmhhmd
.hhmmdQUUQdddmhhmd
..hhmdQOQddmmmhhd
...OOQddmdmmmhHHh
...pQQmmmhhhhhHHh
...pe...hhhhhhHHH
...pe.......hhhHH
...pe..........hH
...pe...........h"""
HAND = """
.KSSS
KJJJJS
KSSSSK
NKSKKN
.pNNp"""
STAR = '..H\n..U\nUHHHU\n..U\n..H'


def pose(action, i, origin=(50,60)):
    pix = {}
    def draw(x,y,art):
        for j,row in enumerate(art.strip().splitlines()):
            for l,c in enumerate(row):
                if c!='.':
                    pix[x+l,y+j]=c

    def stroke(x,y,u,v,r,color):
        length=max(abs(u-x),abs(v-y),1)
        for t in range(length+1):
            cx=round(x+(u-x)*t/length)
            cy=round(y+(v-y)*t/length)
            for dx in range(-r,r+1):
                for dy in range(-r,r+1):
                    if dx*dx+dy*dy<=r*r+1:
                        pix[cx+dx,cy+dy]=color

    walk=action=='walk'
    death=action=='death'
    slam=action=='aoe'
    rage=action=='enrage'
    call=action=='summon'
    a=i if action=='attack01' or slam else 0
    phase=i if walk else 0
    step=[0,4,6,4,0,-4,-6,-4][phase]
    bob=[-1,-2,0,1,-1,-2,0,1][phase] if walk else 0
    x=[0,-2,-4,4,7,3,0][a]
    y=-27+bob+[0,2,-2,-1,3,2,0][a]
    if rage or call:
        y+=[0,2,3,-2,-3,-1,0][i]
    if action=='hurt':
        x=[-3,-6,-3,0][i]
        y+=[0,2,1,0][i]
    if death:
        x=[0,-4,-5,-3,0,4,6,6][i]
        y+=[0,-1,3,8,11,15,16,16][i]

    # Back of the mantle flares as his weight comes forward.
    for j in range(24):
        edge=x-10-(j*(7+abs(step)+max(x,0)))//24
        v=y+j
        if v<0:
            stroke(edge,v,x+1,v,0,'B' if j<22 else 'O')
            stroke(edge,v,edge+3,v,0,'I' if j<22 else 'Q')
            draw(edge,v,'F' if j<22 else 'U')
            if j<17:
                draw(edge-2,v,'YVVY' if j%5<3 else '.YV')
    for s in (1,-1):
        foot=(s*step if walk else s*(6+int(a in (3,4))*3))
        lift=max(0,round(s*4*math.cos(phase*math.pi/4))) if walk else 0
        if death:
            foot-=i*2
        stroke(x+s*4,y+12,foot,-6-lift,3,'p')
        stroke(x+s*4,y+12,foot,-6-lift,2,'e')
        draw(foot-3,-8-lift,BOOT)
    draw(x-8,y,TORSO)
    nod=int(action=='idle' and i in (2,3,4))
    hx=x-5+(min(i,4) if death else 0)
    hy=y-17+nod+int(a==1)
    draw(hx,hy,HEAD)
    if rage or call:
        if i in (2,3,4,5):
            draw(hx+12,hy+16,'AAAAAA\nAJJJJA\nAArraA\nCDDDDC')
    if action=='hurt' or (death and i>1):
        draw(hx+12,hy+10,'SSSSSSSS\nAASSAAAS')
    draw(x-6,y+4,'..Q\n.QUQ\nQUHUQ\n.OQO')
    if death and i>=5:
        # He drops to his knees, folds over his arm, and the pelt settles over him.
        pix.clear()
        lift=[3,0,1][i-5]
        draw(-17,-8,BOOT)
        draw(-11,-12-lift,TORSO)
        draw(4,-21-lift,HEAD)
        draw(16,-11-lift,'SSSSSSSS\nAASSAAAS')
        draw(-10,-16-lift,WOLF)
        draw(-19,-8-lift,'.....VVVVVVVVVVYY\n...VVHHHHHHHVVVVVY\n..VHHHHHHVVVVYYYYY\n.VVVVVVVYYYYYYZZZ\n.YYVYYYYYZZZZZZZ\nBIIYYYYZZZZZBBB\nBBBIIIBBBBBBBBBB\nOQQQQQQQQQQQO')
        if i==6:
            draw(-24,-5,'..Y..V\n.ZYY\nZZYYZ..Z')
            draw(24,-6,'Y...Y\n..ZY\n.YYZY')

    # Both hands track points on a single rigid shaft throughout the swing.
    angle=[45,21,-62,49,94,71,45][a]+step
    gx=x+11+[0,1,-7,4,1,0,0][a]
    gy=y+10+[0,-2,-9,-3,-1,0,0][a]
    if slam:
        angle=[45,9,-44,0,97,96,45][a]
        gy=[-17,-20,-28,-29,-15,-15,-17][a]
    if call or rage:
        angle=[45,42,63,12,8,15,45][i]
        gy+=[0,1,3,-6,-7,-4,0][i]
    if death:
        gx=[11,8,7,9,12,13,14,14][i]
        gy=[-17,-16,-13,-10,-7,-9,-7,-7][i]
        angle=[45,55,73,79,69,72,69,69][i]
    c,s=math.cos(math.radians(angle)),math.sin(math.radians(angle))
    def grip(t):
        return gx+round(s*t),gy-round(c*t)
    hands=[]
    for side in (1,-1):
        if death and i>=3:
            break
        u,v=grip(6 if side==1 else -6)
        elbow=(x+side*9,y+11 if a!=2 else y+4)
        for radius,tone in [(3,'p'),(2,'f'),(1,'g')]:
            stroke(x+side*7,y+6,*elbow,radius,tone)
            stroke(*elbow,u,v,radius,tone)
        hands.append((u,v))
    if not death or i<5:
        if not (call or rage) or i not in (2,3,4,5):
            draw(hx+5,hy+15,'CDDEEEDDDCCCCCDEEED\nACDEEDCCAAAAAACDDD\n.ACDEEDDCCACDDEDDC\n..ACDEGEEDCDDEEDC\n..ACCDEEDDCDDEDC\n...ACDEEDCCCDEC\n...AQUQOCCCQUQO\n....OQO.AC.OQO\n....DDD....DDC\n.....C......C')
        draw(x-20,y-5,WOLF)
        draw(x-8,y+9,'..OQQQ\n.OQUOO\nOQUOpe\nOOpeef\n.peef')

    if death and i>=4:
        draw(-1,-4,'QQO'+'e'*25+'OQ')
        draw(24,-7,'......hhhhhH\n...hhhmmhhhH\n.ohmQmmmhHHH\nQQmQUQmhhHH\n.ommQmmhhHH\n...hhhhhHHH\n......hhhHHH')
    else:
        for radius,tone in [(2,'k'),(1,'e'),(0,'g')]:
            stroke(*grip(-13),*grip(18),radius,tone)
        for t in (-13,12):
            u,v=grip(t)
            draw(u-1,v-1,'QUQ\nUHO\nOQO')
        rows=AXE.strip().splitlines()
        for dy in range(-31,30):
            for dx in range(-31,31):
                j=round(dx*c+dy*s)+4
                l=round(dy*c-dx*s)+25
                if 0<=l<len(rows) and 0<=j<len(rows[l]) and rows[l][j]!='.':
                    pix[gx+dx,gy+dy]=rows[l][j]
    for u,v in hands:
        draw(u-2,v-2,HAND)
    if action=='attack01' and a in (3,4):
        for deg in range((-115 if a==3 else -50),(-13 if a==3 else 26)):
            t=math.radians(deg)
            draw(gx+round(27*math.cos(t)),gy+round(27*math.sin(t)),'HU')
    if slam and i in (4,5):
        for side in (-1,1):
            for j in range(4):
                u=side*(8*i-j*6)
                stroke(u,-2,u+side*4,-5-(4-j)*(6-i),1,'Q')
                stroke(u,-2,u+side*4,-5-(4-j)*(6-i),0,'H')
    if (rage or call) and i in (2,3,4,5):
        for side in (-1,1):
            for j in range(3):
                draw(side*(19+j*4),-i*5-j*7,STAR if call else '..G\n.EG\nDED\n.D')
    pix={(u,v):color for (u,v),color in pix.items() if v<0}
    left,top=map(min,zip(*pix))
    right,bottom=map(max,zip(*pix))
    rows=[''.join(pix.get((u,v),'.') for u in range(left,right+1)) for v in range(top,bottom+1)]
    return [dict(op='grid',x=origin[0]+left,y=origin[1]+top,rows=rows)]
