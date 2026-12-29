#include "../sprite_canvas.h"
#include "../sword_cut.h"
#include <map>

// Landmarks use a 920 x 460 coordinate system, layers retain the original pixels.
constexpr double S=1774./920;
constexpr int X=920,Y=1110,W=X*2,H=Y+250;
const string roles[]={"dawn_hound","dawn_captain","dawn_priest","dawn_inquisitor","raised_guard","raised_bow","abyss_demon","wraith"};
T at(P dst,P src,double angle=0,double sx=1,double sy=1){
    return join(move(dst.x,dst.y),join(pivot({0,0},angle),join(CGAffineTransformMakeScale(sx,sy),move(-src.x,-src.y))));
}
P mix(P a,P b,double u){return {a.x+(b.x-a.x)*u,a.y+(b.y-a.y)*u};}
double angle(P a,P b){return atan2(b.y-a.y,b.x-a.x)*180/M_PI;}
T bone(P a,P b,P u,P v){
    double length=hypot(a.x-b.x,a.y-b.y)/hypot(u.x-v.x,u.y-v.y);
    return join(at(a,{0,0},angle(a,b),length,1),at({0,0},u,-angle(u,v)));
}
Image source(NSString*file){
    Image im=readPNG([@"../../../docs/chaos/concepts/" stringByAppendingString:file]);
    auto c=context(1774,887);paint(c,im);CGImageRelease(im);
    auto p=(unsigned char*)CGBitmapContextGetData(c);
    for(int y=0;y<887;y++)for(int x=0;x<1774;x++,p+=4){
        int r=p[0],g=p[1],b=p[2];
        if(b>29&&b<83&&r<67&&g<45&&b-r>=4&&r-g>10&&r-g<41)memset(p,0,4);
    }
    im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
struct Part{Image im;T place;};
Part cut(Image im,initializer_list<P> poly){
    double x=920,y=460,w=0,h=0;
    for(P v:poly){x=min(x,v.x);y=min(y,v.y);w=max(w,v.x);h=max(h,v.y);}
    auto c=context(ceil((w-x)*S),ceil((h-y)*S));
    CGContextScaleCTM(c,S,S);CGContextTranslateCTM(c,-x,-y);
    CGContextAddLines(c,poly.begin(),poly.size());CGContextClosePath(c);CGContextClip(c);
    paint(c,im,CGAffineTransformMakeScale(1/S,1/S));
    Image piece=CGBitmapContextCreateImage(c);CGContextRelease(c);
    return {piece,at({x,y},{0,0},0,1/S,1/S)};
}
void put(Canvas c,Part p,T tr=identity){paint(c,p.im,join(tr,p.place));}
void limb(Canvas c,P a,P b,int width,int hex){
    line(c,a,b,width+6,0x190f1c);line(c,a,b,width,hex);
    line(c,{a.x,a.y-width*.19},{b.x,b.y-width*.19},width*.38,0xffcb87,.27);
}
void pulse(Canvas c,P p,double strength,int hue,double rad=34){
    if(strength<=0)return;
    for(int j=0;j<12;j++){
        double a=j*M_PI/6+strength*.25,r=rad*(.45+.7*strength)*(1+.11*(j%3));
        line(c,{p.x+r*cos(a),p.y+r*sin(a)},{p.x+(r+7)*cos(a),p.y+(r+7)*sin(a)},3,hue,strength);
    }
}
struct Motion{
    int n; double t,phase,step=0,hit=0,strike=0,fall=0,cast=0,lift=0;
    bool walk,attack,death,block,aoe,rage,call,heal,rising=false,armOnly=false;
    Motion(string act,int f,int count):n(f),t(f/double(count-1)),phase(f*2*M_PI/count),walk(act=="walk"),attack(act=="attack01"),death(act=="death"),block(act=="block"),aoe(act=="aoe"),rage(act=="enrage"),call(act=="summon"),heal(act=="heal"){
        if(walk){step=cos(phase);lift=4*cos(2*phase);}
        else if(act=="hurt"||block)hit=key(t,{0,1,.68,.44,.17,0});
        else if(attack||aoe||heal)strike=key(t,{0,-.28,-.67,-.55,.8,1,.58,.21,0});
        else if(death)fall=key(t,{0,0,.13,.34,.58,.83,.97,1,1});
        else lift=1.9*(cos(phase)-1);
        if(call||rage||aoe)cast=key(t,{0,.2,.6,.87,1,.87,.62,.22,0});
    }
};
Image dawn,front,bones,abyss;
void hound(Canvas c,Motion m){
    static auto trunk=cut(front,{{684,262},{721,244},{753,265},{791,234},{837,262},{839,307},{812,322},{780,308},{751,327},{723,336},{691,332},{675,309}});
    static auto tail=cut(front,{{808,247},{861,233},{879,175},{914,195},{909,272},{829,277}});
    static auto head=cut(front,{{584,267},{626,215},{700,207},{747,248},{709,263},{699,296},{679,311},{659,298},{601,309}});
    static auto jaw=cut(front,{{611,298},{628,292},{651,281},{664,288},{649,312},{610,312}});
    static auto medal=cut(front,{{660,312},{683,296},{699,317},{693,338},{667,341}});
    static auto ear=cut(front,{{660,246},{673,233},{695,228},{751,238},{729,260},{686,261}});
    static auto fore=cut(front,{{710,293},{748,303},{764,335},{734,346},{708,325}});
    static auto leg=cut(front,{{677,376},{692,359},{730,330},{757,334},{755,343},{717,359},{701,373}});
    static auto paw=cut(front,{{674,381},{681,370},{694,369},{707,374},{700,387},{675,389}});
    static auto thigh=cut(front,{{777,278},{807,261},{833,268},{848,316},{868,339},{855,351},{815,328},{799,300}});
    static auto shin=cut(front,{{846,329},{862,331},{885,376},{864,384},{855,360}});
    static auto foot=cut(front,{{854,396},{857,381},{881,372},{890,382},{892,396}});
    double run=m.walk?sin(m.phase):0,fall=m.fall,lunge=m.strike;
    double leap=m.walk?key(m.t,{0,4,-8,-17,-12,4,0,-6,0}):0;
    T body=at({751-68*lunge+25*m.hit,293+m.lift+leap+74*fall-34*max(0.,lunge)},{751,293},-4*run+4*lunge-6*fall,1+.07*run,1);
    put(c,tail,join(body,pivot({819,261},12*sin(m.phase)+26*fall-12*lunge)));
    for(int k=0;k<4;k++){
        bool rear=k%2,far=k<2;
        double a=m.phase+(far?.91:0)+(rear?2.36:0);
        P hip=pt(body,rear?P{811,287}:P{718,307});
        // Stance traverses half a 440 native pixel stride at constant speed.
        double u=a/(2*M_PI)-floor(a/(2*M_PI)), reach=110/S;
        double dx=m.walk?reach*(u<.5?cos(a):4*u-3):(far?32.:-32.)*(rear?-1:1);
        double up=m.walk?max(0.,sin(a))*39:0;
        P toe={(m.walk?(rear?811.:718.):hip.x)+(rear?35:-52)+dx-(rear?-20:54)*lunge,394-up-(rear?6:51)*max(lunge,0.)};
        toe=mix(toe,{hip.x+(rear?39:-82)+(far?19:-13),393},fall);
        P knee=mix(hip,toe,.43);
        knee.x+=(rear?22:29)*(1-fall);knee.y-=10*fall;
        P ankle={toe.x+6,toe.y-12};
        if(m.walk&&!rear){
            // Fold the paw under the chest without changing its planted path.
            hip.x+=.23*dx;
            knee=bendJoint(hip,ankle,63,1);
        }
        CGContextSaveGState(c);if(far)CGContextSetAlpha(c,.83);
        limb(c,hip,knee,18,0x8e5039);limb(c,knee,ankle,10,0xc79977);
        if(rear){
            put(c,thigh,bone(hip,knee,{807,282},{857,340}));
            put(c,shin,bone(knee,ankle,{855,337},{876,381}));
            put(c,foot,at(toe,{873,395},up*.4));
        }else{
            put(c,fore,bone(hip,knee,{719,305},{749,336}));
            put(c,leg,bone(knee,ankle,{749,336},{693,376}));
            put(c,paw,at(toe,{690,385},up*.4));
        }
        CGContextRestoreGState(c);
    }
    put(c,trunk,body);
    T neck=join(body,pivot({697,285},-5*run+12*lunge+15*m.hit-23*fall));
    put(c,head,neck);put(c,ear,join(neck,pivot({669,245},run*11-18*fall)));
    put(c,jaw,join(neck,pivot({651,287},-24*(m.attack?sin(m.t*M_PI):.16))));
    put(c,medal,join(neck,pivot({678,295},14*run-18*lunge+27*fall)));
}
struct Legs{Part upper,lower,foot;P hip,knee,ankle,sole;};
void stride(Canvas c,Legs legs,P waist,double spread,Motion m,T body,bool right=false){
    for(int i=0;i<2;i++){
        double side=i?1:-1,sign=right?1:-1;
        P hip=pt(body,{waist.x+side*(m.walk?7:spread*.52),waist.y});
        double dx=side*spread,dy=0,roll=0,bend=9;
        if(m.walk){
            int k=(m.n+i*8)%16;
            double u=max(0,k-8)/8.;
            dx=sign*(k<=8?57-14.25*k:key(u,{-57,-61,-50,-29,-3,26,48,57,57}));
            dy=-key(u,{0,4,10,17,21,17,10,4,0});
            roll=sign*(k<=8?key(k/8.,{-8,0,0,0,0,0,0,3,12}):key(u,{12,19,21,15,7,0,-6,-10,-8}));
            bend+=17*sin(u*M_PI);
        }
        P sole=mix({waist.x+dx,legs.sole.y+dy},{waist.x-sign*(i?105:52),legs.sole.y-4},m.fall);
        T shoe=at(sole,legs.sole,roll+sign*64*m.fall,(m.walk||m.death)?1:(side*sign),1);
        P ankle=pt(shoe,{legs.sole.x+10,legs.ankle.y});
        P knee=mix(hip,ankle,.5);knee.x+=bend*(m.walk?sign:side);
        knee=mix(knee,{sole.x+sign*38,sole.y-23},m.fall);
        limb(c,hip,knee,right?9:24,right?0xe1b07e:0x37243a);
        limb(c,knee,ankle,right?8:20,0x71412d);
        put(c,legs.upper,bone(hip,knee,legs.hip,legs.knee));
        put(c,legs.lower,bone(knee,ankle,legs.knee,legs.ankle));put(c,legs.foot,shoe);
    }
}
void order(Canvas c,int id,Motion m){
    bool cap=id==1,priest=id==2;
    static Legs greaves={
        cut(dawn,{{93,269},{106,254},{137,260},{123,319},{89,334}}),
        cut(dawn,{{83,322},{94,299},{121,302},{132,327},{108,379},{78,380}}),
        cut(dawn,{{62,395},{64,381},{82,368},{112,371},{121,395}}),
        {118,269},{106,321},{96,379},{86,396}};
    static Legs boots={greaves.upper,greaves.lower,cut(dawn,{{377,395},{381,379},{399,371},{422,377},{426,395}}),{118,269},{106,321},{96,379},{399,396}};
    static Legs plate={
        cut(dawn,{{684,260},{715,273},{699,329},{673,330}}),
        cut(dawn,{{672,324},{686,298},{706,319},{692,372},{675,386},{661,376}}),
        cut(dawn,{{637,395},{642,378},{666,367},{698,381},{706,395}}),
        {699,270},{688,319},{674,378},{668,396}};
    static auto blue=cut(dawn,{{45,366},{97,248},{147,242},{181,302},{226,343},{244,229},{276,246},{324,348},{259,388},{242,356},{230,322},{85,318},{73,371}});
    static auto armor=cut(dawn,{{96,211},{101,178},{115,174},{112,144},{145,104},{180,105},{195,135},{195,166},{235,182},{244,218},{202,209},{161,238},{176,351},{129,354},{125,275},{106,257},{111,242}});
    static auto plume=cut(dawn,{{138,111},{151,71},{210,50},{291,70},{303,206},{247,205},{186,147},{171,124}});
    static auto shield=cut(dawn,{{154,219},{202,197},{251,220},{247,311},{221,387},{176,330},{159,284}});
    static auto sword=cut(dawn,{{11,101},{37,91},{90,194},{102,198},{95,217},{95,246},{111,260},{87,273},{72,251},{58,236},{36,230}});
    static auto robe=cut(dawn,{{369,214},{388,196},{373,170},{403,107},{465,105},{493,172},{490,190},{517,197},{500,262},{503,308},{522,368},{448,386},{432,374},{373,377},{377,312},{401,222}});
    static auto sleeve=cut(dawn,{{474,220},{501,199},{514,213},{529,255},{520,304},{498,280},{480,264}});
    static auto palm=cut(dawn,{{501,235},{505,215},{524,191},{558,201},{554,237}});
    static auto ball=cut(dawn,{{518,167},{554,166},{554,206},{524,205},{518,194}});
    static auto staff=cut(dawn,{{302,86},{382,83},{390,149},{368,191},{374,228},{376,395},{356,395},{354,294},{339,295},{344,219}});
    static auto judge=cut(dawn,{{689,215},{689,193},{665,188},{671,179},{703,133},{723,126},{701,82},{731,48},{825,51},{820,125},{865,159},{909,353},{809,377},{801,315},{776,273},{768,364},{714,364},{707,267},{685,275},{687,224}});
    static auto glove=cut(dawn,{{622,173},{641,164},{655,167},{658,183},{650,200},{630,205},{623,194}});
    // Reuse the painted articulated vambrace and its flared cuff from the concept.
    static auto steel=cut(dawn,{{657,185},{666,187},{683,193},{691,198},{693,211},{687,224},{676,231},{662,225},{657,218},{659,211},{655,205}});
    // Rebuild the breastplate under the original book from the opposite lapel.
    static auto lapel=cut(dawn,{{721,173},{704,155},{679,168},{665,182},{691,191},{690,230},{688,255},{718,256},{719,216},{712,211},{714,187}});
    static auto lining=cut(dawn,{{834,199},{863,251},{905,351},{815,376},{812,302},{829,254}});
    static auto belt=cut(dawn,{{709,216},{749,216},{749,235},{709,235}});
    static auto fold=cut(dawn,{{765,158},{819,133},{851,146},{847,165},{816,155},{775,174}});
    auto armoredArm=[&](P start,P bend,P fist){
        auto plateSegment=[&](P a,P b,double width){
            T tr=bone(a,b,{687,214},{659,198});
            tr=join(tr,at({673,206},{673,206},0,1,width));
            put(c,steel,tr);
        };
        // Overlap the two pieces at the elbow, with the cuff under the fist.
        plateSegment(mix(start,bend,.04),mix(start,bend,1.08),1.08);
        plateSegment(mix(bend,fist,-.08),mix(bend,fist,.86),.92);
    };
    static auto hammer=cut(dawn,{{547,71},{659,36},{706,65},{698,133},{641,149},{657,176},{652,196},{676,283},{663,298},{646,286},{635,218},{620,201},{622,167},{625,151},{562,159}});
    P waist=cap?P{151,263}:priest?P{440,272}:P{739,267};
    double f=m.fall,p=m.strike,z=m.cast,run=m.step,dir=priest?1:-1;
    if((m.attack||m.aoe)&&!priest)
        p=cap?key(m.t,{0,-.21,-.51,-.48,.12,.65,.53,.2,0}):key(m.t,{0,-.34,-.6,-.52,-.1,.55,1,.52,0});
    double shift=dir*(p*32-m.hit*16)+f*dir*34;
    double down=m.lift+abs(p)*8+m.hit*9+f*70+sin(f*M_PI)*7-10*z;
    double lean=dir*(m.walk?6:9*p-10*m.hit)+dir*79*f-(m.rage?12*z:0);
    if(priest&&(m.attack||m.heal)){shift=0;down=0;lean=0;}
    const bool cut=cap&&(m.attack||m.aoe);
    const SwordCut swing(m.t);
    if(cut){shift=.5*swing.dx;down=.5*swing.dy;lean=swing.lean;}
    const bool hammerStrike=!cap&&!priest&&(m.attack||m.aoe);
    if(hammerStrike){
        // Commander's weight transfer, expressed in the smaller Dawn rig.
        shift=.55*key(m.t,{0,20,39,10,-54,-61,-32,-14,0});
        down=.55*key(m.t,{0,10,-25,-22,27,42,18,8,0});
        lean=key(m.t,{0,5,11,0,-12,-15,-7,-3,0});
        p=-lean/15;
    }
    T body=at({waist.x+shift,waist.y+down},waist,lean,m.walk?.87:1-.26*f,m.walk&&priest?.92:1);
    stride(c,cap?greaves:priest?boots:plate,waist,cap?59.:priest?43.:72.,m,body);
    if(cap||!priest){
        T cape=join(body,at(waist,waist,m.walk?-11+4*sin(m.phase):p*6,1-.73*f,1));
        if(cap)put(c,blue,cape);
        if(!cap)put(c,lining,join(cape,at({688,199},{834,199},0,-1,1)));
        P shoulder=pt(body,cap?P{112,204}:P{693,181});
        P grip=cap?P{77,234}:P{641,185};
        double slash=m.attack?key(m.t,{0,22,47,38,-60,-111,-94,-44,0}):0;
        if(m.aoe)slash=key(m.t,{0,17,33,49,-49,-78,-71,-42,0});
        P hand=pt(body,{grip.x+run*13-63*max(0.,p),grip.y+7*run+(p<0?108:37)*p-51*z});
        // Match the resting grip and the sword's painted angle.
        if(cut){
            slash=swing.angle+26+lean;
            hand=pt(body,{77+.5*(swing.hand.x-145),234+.5*(swing.hand.y-460)});
        }
        if(!cap){
            hand=pt(body,{682+run*6,201+run*4-33*z});
            slash=-39+13*z;
        }
        if(hammerStrike){
            slash=m.aoe?key(m.t,{-39,-15,116,43,-54,-59,-57,-46,-39})
                       :key(m.t,{-39,-17,111,39,-25,-51,-46,-40,-39});
            hand={682+shift+key(m.t,{0,5,104,-26,-34,-18,-8,-2,0}),
                  201+down+key(m.t,{0,-17,-133,-111,10,28,12,8,0})};
            if(m.aoe)hand.y+=key(m.t,{0,0,0,0,18,34,19,6,0});
        }
        if(m.call||m.rage)hand.x-=z*(cap?47:15);
        hand=mix(hand,{waist.x-81,321},f);
        P elbow=mix(shoulder,hand,.49);elbow.y+=16+11*abs(p);
        if(cut){
            elbow=pt(body,{77+.5*(swing.elbow.x-145),234+.5*(swing.elbow.y-460)});
        }else if(hammerStrike){
            shoulder.x+=key(m.t,{0,0,39,0,0,0,0,0,0});
            shoulder.y-=key(m.t,{0,3,29,12,0,0,0,0,0});
            elbow=bendJoint(shoulder,hand,64,1);
        }
        if(cap){limb(c,shoulder,elbow,30,0x473142);limb(c,elbow,hand,25,0x796777);}
        else{
            if(!hammerStrike)elbow=bendJoint(shoulder,hand,64,1);
            armoredArm(shoulder,elbow,hand);
        }
        if(cap)put(c,plume,join(body,pivot({157,108},run*8+p*12+sin(m.phase)*2)));
        put(c,cap?armor:judge,body);
        double turn=slash+run*7+12*m.hit+(m.call?29*z:0);
        turn=turn*(1-f)-f*(cap?70:79);
        T weapon=at(hand,grip,turn);
        if(!cap){
            CGContextSaveGState(c);
            CGContextConcatCTM(c,body);
            auto panel=[&](int color,initializer_list<P> points){
                CGContextSetRGBFillColor(c,(color>>16)/255.,((color>>8)&255)/255.,(color&255)/255.,1);
                CGContextAddLines(c,points.begin(),points.size());
                CGContextFillPath(c);
            };
            panel(0x160e20,{{768,163},{807,147},{830,190},{836,236},{817,267},{778,262}});
            panel(0x332333,{{777,184},{805,163},{824,188},{830,233},{815,253},{790,246}});
            panel(0x493244,{{779,190},{808,167},{822,188},{808,186},{796,200}});
            panel(0x231527,{{791,245},{814,195},{807,236},{830,215},{817,255}});
            CGContextRestoreGState(c);
            put(c,belt,join(body,at({800,228},{729,225},-21,1.52,1)));
            put(c,fold,join(body,move(0,9)));
            put(c,lapel,join(body,at({740,173},{721,173},0,-1.07,1)));
            P lower=pt(weapon,{654,244}), upper=pt(body,{803,177});
            if(hammerStrike)
                upper=pt(body,{803-key(m.t,{0,8,32,46,23,16,8,3,0}),177-key(m.t,{0,0,17,9,0,0,0,0,0})});
            // Let the shoulder follow the haft when both links reach full extension.
            double reach=hypot(lower.x-upper.x,lower.y-upper.y);
            if(reach>130)upper=mix(lower,upper,130/reach);
            P bend=bendJoint(upper,lower,65,1);
            armoredArm(upper,bend,lower);
        }
        if(hammerStrike&&(m.n==3||m.n==4)){
            auto arc=[](double degrees){
                double a=degrees*M_PI/180;
                return P{715+173*cos(a),181+173*sin(a)};
            };
            for(int j=0;j<68;j++){
                double a=(m.n==3?252:201)+j;
                line(c,arc(a),arc(a+1),(68-j)*.15,0xffc15e,.8);
                line(c,arc(a),arc(a+1),(68-j)*.07,0xfff9d6);
            }
        }
        put(c,cap?sword:hammer,weapon);
        if(!cap)put(c,glove,join(weapon,move(13,59)));
        if(cap){
            P guard=pt(body,{198+20*run-54*(m.block?m.hit:0)-75*(m.aoe?max(p,0.):0),242-24*m.hit+18*z});
            guard=mix(guard,{waist.x+9,363},f);
            put(c,shield,at(guard,{198,242},-5*p+6*run+80*f,m.walk?.72:1,1));
        }
        if(m.aoe&&m.n>=6){
            double a=(m.n-6)*.5;
            for(int j=0;j<13;j++){
                double dx=(j-6)*(11+17*a);
                line(c,{waist.x-(cap?71:223)+dx,391},{waist.x-(cap?71:223)+dx*1.14,388-(11+j%4*10)*(1-a)},4,0xffc448,1-a);
            }
        }
        if(m.call||m.rage)pulse(c,pt(body,{727,183}),z,m.rage?0xff5327:0xffe189,74);
    }else{
        double cast=m.attack?key(m.t,{0,.93,1,.76,.35,.08,-.14,-.07,0}):m.heal?key(m.t,{0,.24,.63,.94,1,.96,.59,.22,0}):0;
        double staffCast=m.attack?cast:0;
        P grip=mix(pt(body,{357+run*17-35*staffCast,222+run*7-15*staffCast}),{waist.x-65,369},f);
        P elbow=mix(pt(body,{395,215}),grip,.55);
        elbow.y+=staffCast*11;
        limb(c,pt(body,{395,215}),elbow,30,0xcb9477);
        limb(c,elbow,grip,22,0x99553c);
        if(staffCast>0)limb(c,elbow,mix(elbow,grip,.16),29,0xe5bd91);
        T rod=at(grip,{357,222},run*6-24*staffCast-85*f);
        put(c,staff,rod);
        if(m.attack){
            P sun=pt(rod,{351,137});
            double light=key(m.t,{1,1,.75,.45,.25,.13,0,0,0});
            for(int r=55;r>5;r-=5)line(c,sun,{sun.x+.2,sun.y},r*2,0xffcb43,.12*light);
            line(c,sun,{sun.x+.2,sun.y},16,0xfffce6,light);
            pulse(c,sun,light,0xffec94);
        }
        put(c,robe,body);
        T arm=join(body,pivot({484,214},-10*run-(m.heal?18:0)*cast-7*m.hit));
        put(c,sleeve,arm);put(c,palm,arm);
        if(f<.6){
            P orb=pt(arm,{536,191+4*sin(m.phase)-12*cast});
            if(m.heal){
                put(c,ball,at(orb,{536,191},0,1+p*.48,1+p*.48));
                pulse(c,orb,.55+.45*max(p,0.),0xffe997);
            }else limb(c,orb,{orb.x+.3,orb.y},11,0x53789a);
        }
    }
}
void reserve(Canvas c,int id,Motion m);
Image render(int id,string act,int n,int count){
    auto c=context(W,H);CGContextSetLineCap(c,kCGLineCapRound);
    P root[]={{746,395},{154,396},{436,396},{739,396},{249,423},{625,423},{255,432},{713,423}};
    CGContextTranslateCTM(c,X,Y);
    CGContextScaleCTM(c,id<4?S:-S,S);
    CGContextTranslateCTM(c,-root[id].x,-root[id].y);
    bool rise=act=="rise";
    Motion m(rise?"death":act=="bow_arm"?"attack01":act,rise?count-1-n:n,count);
    m.armOnly=act=="bow_arm";
    if(rise){
        m.rising=true;
        m.fall=key(n/8.,{1,.96,.8,.58,.35,.15,.04,0,0});
        if(n==8)m.death=false;
    }
    if(id==0)hound(c,m);
    else if(id<4)order(c,id,m);
    else reserve(c,id,m);
    if(rise&&n<8){
        double t=n/8., power=key(t,{.35,.8,1,1,.93,.8,.55,.27,0});
        P center={root[id].x,416};
        for(int i=0;i<80;i++){
            double a=i*M_PI/40+t*2.7;
            auto ring=[&](double angle,double r){return P{center.x+r*cos(angle),center.y+.185*r*sin(angle)};};
            double r=114+24*t;
            if(i%20<17){
                line(c,ring(a,r),ring(a+.08,r),12,0x20b995,.23*power);
                line(c,ring(a,r),ring(a+.08,r),3,0x85ffe2,power);
            }
            if(i%10==0)line(c,ring(a,r-16),ring(a,r+12),4,0xc0fff1,power);
        }
        for(int i=0;i<14;i++){
            double a=i*2.4+t*3.1,h=(80+i%5*61)*t;
            P q={center.x+(106+19*sin(i))*cos(a),center.y-h+14*sin(a)};
            line(c,q,{q.x+5,q.y+17},11,0x1fd5b6,power*.3);
            line(c,q,{q.x+3,q.y+10},4,0x97ffdf,power);
        }
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
int main(int argc,char**argv){@autoreleasepool{
    dawn=source(@"grips_and_boots/dawn_order.png");front=source(@"grips_and_boots/frontier.png");
    bones=source(@"grips_and_boots/raised.png");abyss=source(@"revised/summons.png");
    NSString *folder=[NSString stringWithUTF8String:argv[1]];
    bool check=argc>2&&string(argv[2])=="check";
    auto review=context(1800,8*224);
    CGContextSetRGBFillColor(review,.168,.08,.205,1);CGContextFillRect(review,CGRectMake(0,0,1800,8*224));
    for(int id=0;id<8;id++){
        if(argc>2&&!check&&roles[id]!=argv[2])continue;
        NSString* dir=[folder stringByAppendingFormat:@"/%s",roles[id].c_str()];
        [[NSFileManager defaultManager]createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        for(string act:{"idle","walk","attack01","hurt","death","block","aoe","enrage","summon","heal","rise","bow_arm"}){@autoreleasepool{
            if(act=="bow_arm"&&id!=5)continue;
            if(act=="rise"&&id!=4&&id!=5)continue;
            if(act=="heal"&&id!=2)continue;
            if(act=="attack01"&&id==7)continue;
            if(act=="aoe"&&id!=3&&id!=1&&id!=6)continue;
            if(act=="enrage"&&id!=3&&id!=6)continue;
            if(act=="summon"&&id!=3&&id!=7)continue;
            if(act=="block"&&(id==7||id==0))continue;
            int cols=act=="walk"?4:3,count=act=="walk"?(id==0?32:16):act=="hurt"?6:9;
            vector<Image> frames;
            int half=0,above=0,below=0;
            for(int n=0;n<count;n++){
                int col=act=="idle"&&n==0?0:act=="walk"&&n==6?1:act=="attack01"&&n==2?2:act=="attack01"&&n==5?3:act=="death"&&n==8?4:act=="aoe"&&n==5?5:-1;
                auto im=render(id,act,n,count);
                if(col>=0)paint(review,im,at({col*300.+156,id*224.+196},{X,Y},0,id<4?.212:-.212,.212));
                frames.push_back(im);
                auto data=CGDataProviderCopyData(CGImageGetDataProvider(im));auto p=CFDataGetBytePtr(data);
                for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(p[(y*W+x)*4+3]>16){
                    half=max(half,abs(x-X)+1);above=max(above,Y-y);below=max(below,y-Y);
                }
                CFRelease(data);
            }
            if(check||!half){
                if(below>=96||above>=Y||half>=X||half*2*cols>4096)printf("%s %s %d above %d below %d\n",roles[id].c_str(),act.c_str(),half,above,below);
                for(auto im:frames)CGImageRelease(im);continue;
            }
            assert(half<X&&above<Y&&below<100);
            int w=(2*half+31)/16*16,h=(above+123)/16*16;
            auto atlas=context(w*cols,h*(count/cols));
            for(int i=0;i<count;i++){
                int u=(i%cols)*w,v=(i/cols)*h;
                CGContextSaveGState(atlas);CGContextClipToRect(atlas,CGRectMake(u,v,w,h));
                paint(atlas,frames[i],move(u+w/2-X,v+h-100-Y));CGContextRestoreGState(atlas);
                CGImageRelease(frames[i]);
            }
            auto sheet=CGBitmapContextCreateImage(atlas);save(sheet,[dir stringByAppendingFormat:@"/%s.png",act.c_str()]);
            CGImageRelease(sheet);CGContextRelease(atlas);
        }}
    }
    save(CGBitmapContextCreateImage(review),[folder stringByAppendingString:@"/review.png"]);
}}
void skeleton(Canvas c,bool archer,Motion m){
    static Legs tibia={
        cut(bones,{{281,313},{298,299},{334,338},{325,362},{302,360}}),
        cut(bones,{{306,338},{332,344},{323,373},{317,409},{287,409},{292,376}}),
        cut(bones,{{288,419},{295,400},{312,397},{354,403},{364,423},{307,423}}),
        {291,313},{318,350},{307,407},{330,422}};
    static auto guard=cut(bones,{{181,142},{225,115},{300,142},{300,189},{308,171},{288,231},{299,314},{288,315},{268,398},{217,387},{228,322},{181,309},{184,273},{210,268},{226,207}});
    static auto skull=cut(bones,{{164,162},{192,51},{313,32},{358,122},{307,144},{317,183},{238,190},{215,172}});
    static auto shield=cut(bones,{{288,216},{314,182},{385,159},{441,218},{419,323},{380,311},{365,358},{295,317}});
    static auto blade=cut(bones,{{81,66},{115,57},{187,186},{166,213},{179,243},{189,271},{161,285},{127,245},{110,217}});
    static auto mantle=cut(bones,{{456,309},{496,208},{532,181},{485,110},{526,82},{584,132},{593,172},{580,233},{571,316},{509,369},{497,326},{463,327}});
    static auto rib=cut(bones,{{558,206},{584,166},{624,158},{652,173},{676,224},{668,267},{712,315},{668,317},{632,410},{611,369},{602,324},{556,319},{585,278}});
    static auto hood=cut(bones,{{565,166},{590,55},{687,70},{697,135},{677,172},{654,173},{629,192},{583,186}});
    static auto pull=cut(bones,{{635,193},{654,174},{685,175},{687,215},{648,211}});
    static auto grip=cut(bones,{{793,200},{815,190},{852,191},{847,225},{793,224}});
    static auto bow=cut(bones,{{762,15},{821,21},{852,174},{844,178},{843,235},{861,322},{788,369},{753,365},{753,322},{805,242},{812,182},{796,111},{762,46}});
    static auto arrow=cut(bones,{{685,180},{871,180},{871,165},{918,170},{911,203},{871,205},{871,191},{685,191}});
    double f=m.fall,p=m.strike,walk=m.step;
    if(m.attack&&!archer)p=key(m.t,{0,-.4,-.54,-.22,.33,.79,1,.53,0});
    double x=archer?625:249;
    T body=at({x+(archer?0:29*p)-m.hit*18+16*f,297+m.lift+98*f+12*m.hit},{x,297},(archer?0:p*10)+m.walk*6-8*m.hit+56*f,m.walk?.82:1,1-.75*f);
    if(!m.armOnly)stride(c,tibia,{x,305},80,m,body,true);
    if(!archer){
        P wrist=mix(pt(body,{153+walk*29+242*max(p,0.),235+walk*11+157*min(p,0.)}),{326,365},f);
        if(m.attack)wrist=pt(body,{key(m.t,{153,137,135,193,274,350,323,191,153}),
                                  key(m.t,{235,254,285,268,237,214,242,288,235})});
        P joint=pt(body,{207,194}),elbow=mix(joint,wrist,.48);elbow.y+=31*(1-f);
        if(m.attack)elbow=pt(body,{key(m.t,{172,155,143,141,203,278,249,153,172}),
                                    key(m.t,{266,249,206,214,263,237,273,249,266})});
        auto arm=[&](){limb(c,joint,elbow,11,0xdfa671);limb(c,elbow,wrist,10,0xebb982);};
        if(!m.attack)arm();
        put(c,guard,body);
        put(c,skull,at(mix(pt(body,{259,174}),{374,375},f),{259,174},-9*m.hit+p*9+108*f,1-.24*f,1-.29*f));
        double turn=m.attack?key(m.t,{0,28,69,101,110,113,123,69,0}):walk*9+18*m.hit;
        // A cross-body cut in front of the shield, below the jaw.
        double sweep=m.attack?key(m.t,{0,0,.1,.4,.85,1,.85,.35,0}):0;
        T guardPose=at(mix(pt(body,{352+walk*22+37*m.hit-39*p-26*sweep,273-39*m.hit+34*sweep}),{208,390},f),{352,273},walk*6-9*m.hit+63*f+12*sweep,m.walk?.64:1,1-.68*f);
        if(m.attack){put(c,shield,guardPose);arm();}
        put(c,blade,at(wrist,{151,235},turn+103*f));
        if(!m.attack)put(c,shield,guardPose);
    }else{
        double hold=m.attack?key(m.t,{1,0,0,0,0,.15,.57,.86,1}):1;
        if(m.rising)hold=key(1-m.t,{0,0,0,0,0,.1,.35,.72,1});
        P hand=mix(pt(body,{829-54*(1-hold),186+46*(1-hold)}),{654,379},f);
        if(m.walk)hand={694+13*walk,311+m.lift};
        double tilt=m.walk?75+3*walk:88*f+12*(1-hold);
        T wood=at(hand,{829,186},tilt);
        P nock=pt(wood,{(m.walk||(m.death&&!m.rising))?782.:791-110*hold,185});
        P wrist=pt(wood,{811,208});
        if(!m.attack||m.armOnly){
            limb(c,pt(body,{674,206}),wrist,12,0xeabb89);
            for(P tip:{P{782,40},P{767,342}}){
                line(c,pt(wood,tip),nock,4,0x201420);line(c,pt(wood,tip),nock,2,0xe9c392);
            }
            put(c,bow,wood);put(c,grip,wood);
            if(m.rising){
                // Raise the shaft with the bow, then draw it during the last three poses.
                if(m.n<=5)put(c,arrow,join(wood,at({791-110*hold,185},{681,185},-36*max(0,m.n-3))));
            }else if(!m.walk&&!m.death&&(!m.attack||m.n>=5))put(c,arrow,join(wood,move(110*(1-hold),0)));
        }
        if(m.armOnly)return;
        put(c,mantle,join(body,pivot({567,207},walk*7)));
        put(c,rib,body);
        put(c,hood,at(mix(pt(body,{623,179}),{727,378},f),{623,179},7*m.hit+86*f,1-.32*f,1-.37*f));
        if(m.attack&&m.n>0&&m.n<5){
            nock={key(m.t,{681,619,544,583,664,728,728,728,728}),key(m.t,{185,161,127,100,154,219,219,219,219})};
            if(m.n>=3)put(c,arrow,at(nock,{681,185},m.n==3?39:19));
        }
        if(m.walk)nock={601-22*walk,285+m.lift};
        if(m.death&&!m.rising)nock=mix({681,185},{624,399},f);
        if(m.rising&&m.n>5)nock=mix(nock,{624,399},(m.n-5)/3.);
        P elbow=pt(body,{577,217});
        if(m.attack)elbow={key(m.t,{615,557,545,548,577,651,642,622,615}),
                           key(m.t,{270,233,200,192,226,266,267,268,270})};
        limb(c,pt(body,{614,208}),elbow,10,0xe6b686);
        limb(c,elbow,{nock.x-27,nock.y+16},11,0xe6b686);
        put(c,pull,at(nock,{681,185},m.walk?-35:0));
    }
}
void demon(Canvas c,Motion m){
    static auto body=cut(abyss,{{63,196},{102,71},{232,60},{341,73},{442,191},{386,262},{331,255},{323,300},{362,325},{316,378},{276,354},{246,382},{199,327},{163,269},{158,203},{104,248}});
    static auto head=cut(abyss,{{198,39},{316,14},{433,28},{449,130},{410,148},{373,209},{308,215},{281,153},{230,148}});
    static auto hand=cut(abyss,{{31,305},{42,241},{89,206},{166,228},{185,281},{175,345},{115,387},{42,368}});
    static auto back=cut(abyss,{{364,300},{385,235},{445,241},{494,277},{474,353},{411,382},{358,337}});
    static Legs rock={
        cut(abyss,{{303,319},{332,282},{383,345},{377,377},{337,368}}),
        cut(abyss,{{338,349},{375,342},{385,388},{401,414},{351,415},{324,396}}),
        cut(abyss,{{339,432},{352,396},{384,389},{415,400},{435,432}}),
        {326,316},{354,360},{376,405},{387,432}};
    double p=m.strike,f=m.fall*.32,z=m.cast;
    if(m.death&&m.n>=4){
        // The lava shell cracks apart. The largest pieces land before the embers.
        static auto rock=cut(abyss,{{88,188},{131,145},{170,137},{208,151},{190,186},{147,209},{132,194}});
        double t=(m.n-4)/4.;
        for(int j=0;j<21;j++){
            double x=255+(j%7-3)*42.+sin(j*3.)*32*t;
            double h=315-(j/7)*92+(j%3)*18;
            double y=min(403.-(j/7)*12,h+450*t*t-62*t);
            double s=.52+.19*cos(j*2.7);
            put(c,rock,at({x,y},{148,174},j*33+t*136,s,s));
            line(c,{x,y-41-91*t},{x+1,y-48-91*t},4,0xff9632,1-t);
        }
        pulse(c,{250,287},1-t,0xff7c26,132);
        return;
    }
    if(m.attack)p=key(m.t,{0,-.34,-.57,-.28,.25,.79,1,.45,0});
    T core=at({255+41*p-31*m.hit,311+71*f+13*abs(p)+m.lift*2-18*z},{255,311},11*p-11*m.hit+4*f,m.walk?.9:1,1-.68*f);
    stride(c,rock,{255,316},107,m,core,true);
    P far=pt(core,{396-24*m.step-19*p,311-119*z});
    put(c,back,at(far,{414,309},-24*z-24*f,1,1-.8*f));
    put(c,body,core);put(c,head,join(core,pivot({336,187},-16*z+9*p+6*m.hit)));
    P shoulder=pt(core,{158,171});
    P fist=pt(core,{102+31*m.step+(p>0?280:52)*p,302-118*abs(p)-166*z});
    if(m.attack){
        fist={key(m.t,{102,74,63,112,208,334,443,276,102}),
              key(m.t,{302,284,251,268,307,312,293,310,302})};
    }
    if(m.aoe)fist={133+197*z,279-222*z+234*max(0.,p)};
    fist=mix(fist,{155,391},f);
    P elbow=mix(shoulder,fist,.55);elbow.y+=34*(1-f);
    if(m.attack)elbow={key(m.t,{64,33,24,44,104,219,332,166,64}),
                       key(m.t,{216,201,183,209,272,287,254,286,216})};
    static auto lava=cut(abyss,{{74,204},{129,187},{171,195},{211,173},{229,208},{187,245},{167,269},{100,256}});
    limb(c,shoulder,elbow,46,0x462139);limb(c,elbow,fist,44,0x7d3529);
    put(c,lava,bone(shoulder,elbow,{188,202},{108,243}));
    put(c,lava,bone(elbow,fist,{188,202},{108,243}));
    put(c,hand,at(fist,{104,308},-55*p-31*z,1+.12*p,1-.74*f));
    pulse(c,fist,max(z,p),0xff8a21,89);
    if(m.death)pulse(c,{254,390},sin(f*M_PI),0xff6419,98);
}
void ghost(Canvas c,Motion m){
    static auto cape=cut(abyss,{{514,318},{516,209},{616,128},{654,181},{625,263},{615,282},{574,270}});
    static auto robe=cut(abyss,{{579,171},{621,139},{671,113},{767,131},{784,200},{817,247},{769,268},{772,321},{688,364},{608,272}});
    static auto face=cut(abyss,{{638,79},{670,32},{747,35},{776,78},{771,147},{733,178},{671,145}});
    static auto flame=cut(abyss,{{622,366},{675,309},{713,288},{732,344},{763,302},{772,353},{696,429},{636,428}});
    static auto book=cut(abyss,{{747,218},{790,133},{849,62},{896,112},{913,174},{857,267},{805,247}});
    static auto chain=cut(abyss,{{559,338},{618,266},{648,250},{645,277},{606,369}});
    static auto fingers=cut(abyss,{{544,128},{553,83},{622,88},{636,137},{612,170},{631,192},{610,182},{590,156}});
    static auto soul=cut(abyss,{{565,66},{573,12},{605,9},{602,67}});
    double p=m.strike,f=m.fall,z=m.cast,bob=sin(m.phase);
    T torso=at({711+23*p-24*m.hit,230+9*bob+168*f-22*z},{711,230},7*p-11*m.hit+5*m.walk,1-.91*f,1-.91*f);
    put(c,cape,join(torso,pivot({625,162},9*bob+18*m.walk)));
    put(c,flame,join(torso,pivot({718,320},11*bob+19*m.walk)));
    put(c,robe,torso);put(c,face,join(torso,pivot({737,150},10*p-13*z)));
    put(c,chain,join(torso,pivot({630,260},11*bob+24*m.walk)));
    put(c,book,join(torso,pivot({780,232},-14*z-9*p+3*bob)));
    T arm=join(torso,pivot({618,174},41*z+41*p));
    put(c,fingers,arm);
    for(int k=0;k<3;k++){
        P center=pt(arm,{546.+34*k,69+7*sin(m.phase+k*2)-18*(k==1)});
        center.x+=p*71+(k-1)*52*f;center.y-=z*47+f*165;
        put(c,soul,at(center,{583,47},8*bob,(.71+.21*z)*(1-.8*f),(.71+.21*z)*(1-.8*f)));
    }
}
void reserve(Canvas c,int id,Motion m){
    if(id<=5)skeleton(c,id==5,m);
    else if(id==6)demon(c,m);
    else ghost(c,m);
}
