#include "../sprite_canvas.h"
#include <map>
#include <array>

// Source drawings face right. Mirror once on export to match the HD battle pivot.
constexpr int X=720,Y=1024,W=1440,H=1224;
const string names[]={"warrior","bow","iron","shaman","fire","ice","rider"};
T at(P dst,P src,double angle=0,double sx=1,double sy=1){
    return join(move(dst.x,dst.y),join(pivot({0,0},angle),join(CGAffineTransformMakeScale(sx,sy),move(-src.x,-src.y))));
}
double dir(P a,P b){return atan2(b.y-a.y,b.x-a.x)*180/M_PI;}
double dist(P a,P b){return hypot(b.x-a.x,b.y-a.y);}
P mix(P a,P b,double t){return {a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t};}
T segment(P a,P b,P u,P v,double width=1){
    return join(at(a,{0,0},dir(a,b),dist(a,b)/dist(u,v),width),at({0,0},u,-dir(u,v)));
}
Image source(NSString *file,bool keyed,int sageLeft=0,int sageRight=0){
    auto src=readPNG(file);int w=CGImageGetWidth(src),h=CGImageGetHeight(src);
    auto c=context(w,h);paint(c,src);
    auto p=(unsigned char*)CGBitmapContextGetData(c);
    for(int y=0;y<h;y++)for(int x=0;x<w;x++,p+=4){
        int r=p[0],g=p[1],b=p[2];
        if(keyed?(b>28&&b<77&&r<60&&g<36&&b-r>=4&&r-g>10&&r-g<40):p[3]<150)memset(p,0,4);
        // Map the shaman's turquoise stones to sage, preserving the facet contrast.
        if(x>=sageLeft&&x<sageRight&&p[3]&&g>r&&g>=b&&b>r*.85){
            p[0]=round(.55*r+.31*g);
            p[1]=round(.82*g+.06*r);
            p[2]=round(.54*b+.17*g+.06*r);
        }
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);CGImageRelease(src);return im;
}
struct Piece{Image image;P origin;};
Piece cut(Image src,initializer_list<P> points,double dx=0){
    double left=3000,top=3000,right=0,bottom=0;
    for(P p:points){left=min(left,p.x);top=min(top,p.y);right=max(right,p.x);bottom=max(bottom,p.y);}
    auto c=context(right-left,bottom-top);
    CGContextTranslateCTM(c,-left,-top);
    CGContextAddLines(c,points.begin(),points.size());CGContextClosePath(c);CGContextClip(c);
    paint(c,src,move(-dx,0));
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return {im,{left,top}};
}
void put(Canvas c,Piece part,T t=identity){paint(c,part.image,join(t,move(part.origin.x,part.origin.y)));}
struct Art{
    Image base=source(@"../../../docs/chaos/concepts/grips_and_boots/orc_roles_olive.png",true,1000,1432);
    Image up=source(@"../../../docs/chaos/concepts/grips_and_boots/orc_variants_olive.png",true);
    Image men=source(@"fighters.png",false),robes=source(@"mages.png",false,0,678);
    Piece torso[3]={
        cut(men,{{160,0},{480,0},{480,372},{395,367},{368,356},{345,454},{312,431},{301,389},{238,381},{167,375}}),
        cut(men,{{570,0},{965,0},{965,375},{838,335},{818,373},{774,457},{736,404},{711,345},{647,383},{568,395}}),
        cut(men,{{1010,0},{1411,0},{1411,366},{1315,373},{1264,365},{1240,450},{1201,444},{1182,380},{1125,362},{1088,380},{1006,401}})};
    Piece profile[3]={
        cut(men,{{138,503},{483,503},{483,890},{379,866},{354,949},{321,917},{300,873},{245,886},{136,905}}),
        cut(men,{{558,512},{954,512},{954,895},{837,848},{784,945},{753,886},{703,865},{621,894},{560,904}}),
        cut(men,{{1015,507},{1416,507},{1416,887},{1270,863},{1235,935},{1192,948},{1166,882},{1110,876},{1040,911}})};
    Piece shoe=cut(men,{{362,435},{455,426},{481,461},{481,485},{364,485}});
    Piece shin=cut(men,{{353,389},{442,385},{453,432},{386,459},{359,448}});
    Piece thigh=cut(men,{{696,335},{746,363},{717,412},{651,394}});
    Piece heavyBoot=cut(men,{{1256,431},{1352,429},{1371,482},{1251,481}});
    Piece heavyShin=cut(men,{{1249,382},{1332,369},{1350,433},{1273,453}});
    Piece heavyLeg=cut(men,{{1104,343},{1179,349},{1175,401},{1101,419}});
    Piece rest[3]={
        cut(men,{{154,326},{476,326},{476,491},{157,491}}),
        cut(men,{{598,328},{949,328},{949,491},{598,491}}),
        cut(men,{{1050,328},{1401,328},{1401,491},{1050,491}})};
    Piece sleeve[3]={
        cut(base,{{998,425},{1041,379},{1085,382},{1061,444},{1066,487},{1037,514},{1016,472}}),
        cut(up,{{681,476},{748,417},{791,420},{764,484},{743,563},{708,549}}),
        cut(up,{{681,476},{748,417},{791,420},{764,484},{743,563},{708,549}},536)};
    Piece spear=cut(base,{{52,580},{143,494},{147,459},{163,441},{203,441},{277,374},{280,355},{302,340},{323,338},{347,320},{365,257},{382,197},{510,167},{507,299},{464,454},{376,449},{363,333},{344,353},{342,388},{316,403},{287,398},{224,461},{212,491},{168,505},{157,499},{78,598}});
    Piece axe=cut(up,{{165,624},{228,555},{230,520},{256,500},{278,500},{346,420},{351,375},{390,360},{431,300},{352,289},{345,97},{663,79},{650,388},{559,387},{548,547},{451,540},{436,352},{410,383},{418,422},{394,451},{361,449},{295,531},{286,560},{247,572},{224,568},{201,638},{182,632}});
    Piece bracer=cut(base,{{101,442},{135,395},{185,435},{141,480}});
    Piece ironArm=cut(up,{{136,506},{175,451},{249,490},{212,555}});
    Piece pad=cut(men,{{195,190},{245,161},{283,174},{313,190},{321,224},{276,232},{252,247},{210,260}});
    Piece ironPad=cut(men,{{1062,188},{1123,145},{1191,175},{1213,227},{1129,261},{1065,252}});
    Piece fore=cut(base,{{595,378},{683,378},{690,435},{593,442}});
    Piece green=cut(men,{{675,375},{697,354},{723,353},{727,375},{718,393},{688,393}});
    Piece bowArm=cut(base,{{816,389},{875,386},{876,439},{809,450}});
    Piece arrow=cut(base,{{744,370},{925,370},{935,352},{999,353},{999,396},{940,399},{931,384},{784,389},{745,402}});
    Piece grip=cut(base,{{861,394},{877,379},{928,381},{928,438},{869,441}});
    Piece pull=cut(base,{{677,387},{703,363},{734,362},{744,375},{740,425},{687,429}});
    Piece upper=cut(base,{{790,115},{917,116},{950,342},{928,350},{927,369},{877,369},{849,295},{820,219},{789,193}});
    Piece lower=cut(base,{{871,439},{927,438},{939,551},{814,609},{793,550},{851,487}});
    Piece mageBody[3],mageSide[3],staff[3],palm[3],gem[3];
    Art(){
        for(int i=0;i<3;i++){
            mageSide[i]=cut(robes,{{78,0},{682,0},{682,535},{605,540},{584,581},{559,555},{538,597},{475,649},{412,683},{363,564},{298,547},{235,600},{161,650},{72,650}},i*678);
            if(i==0){
                mageBody[i]=cut(base,{{963,115},{1279,109},{1282,318},{1298,391},{1260,438},{1301,579},{1231,563},{1176,635},{1113,626},{1097,556},{1044,582},{1021,625},{963,624},{963,412},{1004,396},{1004,321}});
                staff[i]=cut(base,{{1280,199},{1332,202},{1341,259},{1394,244},{1427,237},{1420,427},{1356,663},{1296,665},{1317,442},{1302,386},{1308,320},{1281,282}});
                palm[i]=cut(base,{{1063,431},{1094,393},{1125,380},{1114,411},{1139,399},{1158,393},{1177,412},{1169,435},{1110,455},{1074,446}});
                // Isolate the crystal without the four plus signs in the concept.
                gem[i]=cut(base,{{1370,148},{1403,185},{1403,217},{1370,250},{1337,217},{1337,185}});
            }else{
                int d=i==2?536:0;
                mageBody[i]=cut(up,{{652,95},{993,98},{993,340},{1020,412},{969,472},{1010,648},{932,644},{909,767},{816,738},{789,654},{728,652},{693,743},{619,745},{611,495},{684,406},{643,388},{663,257}},d);
                staff[i]=cut(up,{{1005,229},{1037,236},{1057,289},{1098,294},{1142,217},{1154,469},{1090,687},{1044,778},{1005,778},{1029,486},{1010,474},{1015,386},{1007,311}},d);
                palm[i]=cut(up,{{773,446},{799,415},{832,402},{813,447},{864,424},{891,441},{880,473},{827,493},{772,484}},d);
                gem[i]=cut(up,{{986,78},{1159,78},{1157,235},{1117,248},{1081,286},{1047,237},{993,230}},d);
            }
        }
    }
};
void linkPart(Canvas c,Piece part,P a,P b,P u,P v,double width){
    CGContextSaveGState(c); CGContextSetLineWidth(c,86);
    CGContextMoveToPoint(c,a.x,a.y);CGContextAddLineToPoint(c,b.x,b.y);
    CGContextReplacePathWithStrokedPath(c);CGContextClip(c);
    put(c,part,segment(mix(a,b,-.14),mix(a,b,1.14),u,v,width));CGContextRestoreGState(c);
}
struct Motion{
    int n; double t,phase,x=0,y=0,lean=0,fall=0,hit=0,power=0;
    bool walk,attack,death,heal,block;
    Motion(string act,int frame,int count):n(frame),t(n/double(count-1)),phase(n*2*M_PI/count),walk(act=="walk"),attack(act=="attack01"),death(act=="death"),heal(act=="heal"),block(act=="block"){
        if(walk){
            y=key(fmod(phase/M_PI,1.),{3,9,7,2,-2,-4,-1,1,3});
            lean=4+sin(2*phase);
        }else if(death){
            fall=key(t,{0,0,.2,.52,.86,.97,1,1,1});
            x=key(t,{0,-46,-41,-21,6,33,67,81,79});
            y=key(t,{0,-9,21,59,83,74,63,45,43});
            lean=key(t,{0,-10,-3,14,24,44,68,84,82});
        }else if(act=="hurt"||block){
            hit=key(t,{0,1,.75,.49,.21,0});x=-32*hit;y=18*hit;lean=-9*hit;
        }else if(attack||heal){
            power=key(t,{0,-.35,-.65,-.25,.95,1,.62,.22,0});
            x=35*power;lean=10*power;y=18*abs(power);
        }else y=-3*(1-cos(phase));
    }
};
void legs(Canvas c,Art&r,Motion m,int id,T body){
    bool heavy=id==2;
    if(id<3&&!m.walk&&!m.death){
        double scale=id==1?1.43:heavy?1.39:1.25;
        put(c,r.rest[id],at({0,0},{id==1?774.:heavy?1217.:328.,477},0,scale,scale));return;
    }
    for(int i=0;i<2;i++){
        double side=i?1:-1,x=side*(id>=3?82:119),y=0,roll=0,bend=23;
        P hip=pt(body,{side*62,-188});
        if(m.walk){
            int k=(m.n+i*8)%16;
            double u=max(0,k-8)/8.;
            x=k<=8?110-27.5*k:key(u,{-110,-117,-96,-57,-4,49,89,110,110});
            y=-key(u,{0,6,19,33,37,30,18,7,0});
            roll=k<=8?key(k/8.,{-9,0,0,0,0,0,0,3,12}):key(u,{12,19,22,17,8,0,-6,-10,-9});
            hip={-side*17*cos(m.phase),-195+m.y};
            bend=key(k/16.,{10,19,26,23,17,11,8,7,12,25,40,52,54,46,32,16,10});
        }else if(m.death){
            x-=(i?214:120)*m.fall;y-=9*m.fall;roll=77*m.fall;
        }
        auto foot=join(move(x,y),pivot({roll>0?53.:-34.,0},roll));
        P ankle=pt(foot,{0,-38});
        auto k=mix(hip,ankle,.5);double f=bend/max(1.,dist(hip,ankle));
        P knee={k.x+(ankle.y-hip.y)*f,k.y-(ankle.x-hip.x)*f};
        if(m.walk)assert((knee.x-hip.x)*(ankle.y-hip.y)>(ankle.x-hip.x)*(knee.y-hip.y));
        if(m.death)knee=mix(knee,{ankle.x+72,-42},m.fall);
        P cuff=mix(ankle,knee,min(.68,52./max(1.,dist(knee,ankle))));
        double mirror=(!m.walk&&!m.death&&!i)?-1:1;
        put(c,heavy?r.heavyBoot:r.shoe,join(foot,at({0,0},heavy?P{1294,477}:P{402,477},0,mirror*1.14,1.12)));
        line(c,knee,cuff,57,0x211323);
        put(c,heavy?r.heavyShin:r.shin,segment(cuff,ankle,heavy?P{1284,388}:P{393,397},heavy?P{1309,435}:P{412,441},1.06*mirror));
        linkPart(c,r.shin,knee,cuff,{391,392},{409,440},1.12);
        line(c,hip,knee,65,0x291724);line(c,hip,knee,54,heavy?0x453544:0x666323);
        if(heavy)linkPart(c,r.heavyLeg,hip,knee,{1132,352},{1139,391},1.25);else linkPart(c,r.green,hip,knee,{716,358},{692,390},1.39);
    }
}
void arm(Canvas c,Art&r,P shoulder,P elbow,P wrist,int id,bool far=false){
    line(c,shoulder,elbow,71,0x20131f);line(c,shoulder,elbow,59,0x60601c);
    linkPart(c,r.green,shoulder,elbow,{716,358},{692,390},1.41);
    line(c,elbow,wrist,54,0x3c1b19);line(c,elbow,wrist,42,0x7d4329);
    if(id==2)put(c,r.ironArm,segment(elbow,wrist,{175,484},{225,523},1));
    else if(id==1)put(c,far?r.bowArm:r.fore,segment(elbow,wrist,far?P{817,418}:P{601,410},far?P{869,418}:P{678,410},1.03));
    else put(c,r.bracer,segment(elbow,wrist,{119,416},{167,456},1.03));
}
void fighter(Canvas c,Art&r,int id,Motion m,T body){
    bool iron=id==2;
    double swing=m.walk?cos(m.phase):0,angle=-9*m.hit+4*swing;
    P hand={-18+21*swing,-160+8*swing};
    if(m.attack){
        if(!iron){
            hand={key(m.t,{-18,-72,-102,-78,49,72,30,-17,-18}),key(m.t,{-160,-214,-257,-264,-272,-267,-244,-214,-160})};
            angle=key(m.t,{0,13,31,37,41,40,31,17,0})-m.lean;
        }else{
            hand={key(m.t,{-18,-38,-13,-12,21,46,21,-24,-18}),key(m.t,{-160,-291,-354,-394,-291,-205,-182,-196,-160})};
            angle=key(m.t,{11,-20,-43,-24,18,64,61,28,11})-m.lean;
        }
    }
    if(m.block)angle-=25*m.hit;
    if(m.death){
        angle=(iron?46:32)*m.fall-m.lean;
        hand=pt(CGAffineTransformInvert(body),mix({-18,-160},{-12,iron?-114.:-75.},m.fall));
    }
    if(iron&&!m.attack&&!m.death)angle+=11;
    T tool=join(body,at(hand,iron?P{264,533}:P{189,466},angle,iron?.97:1.13,iron?.97:1.13));
    P front=pt(tool,iron?P{388,419}:P{309,372}),rear=pt(tool,iron?P{260,534}:P{184,473});
    P far=pt(body,{85,-303}),near=pt(body,{-93,-307});
    P elbow=mix(far,front,.48);elbow.y+=58;elbow.x+=20;
    if(iron && m.attack){
        // Keep the rear elbow behind the axe head while the hands rise.
        elbow={key(m.t,{161,119,-38,-4,227,245,226,194,161}),
               key(m.t,{-261,-383,-408,-430,-217,-228,-225,-302,-261})};
    }
    arm(c,r,far,elbow,front,id);
    double scale=iron?1.39:1.25;
    put(c,m.walk?r.profile[id]:r.torso[id],join(body,at({0,-201},iron?P{1217,m.walk?816.:313.}:P{328,m.walk?817.:314.},0,scale,scale)));
    elbow=mix(near,rear,.45);elbow.x-=58;elbow.y+=32;
    if(iron&&m.attack)
        elbow={key(m.t,{-119,-133,-157,-176,-40,4,-17,-94,-119}),
               key(m.t,{-209,-205,-197,-254,-198,-196,-222,-209,-209})};
    arm(c,r,near,elbow,rear,id);
    put(c,iron?r.ironPad:r.pad,join(body,at({-99,-310},iron?P{1154,219}:P{273,210},6*swing,1.09,1.09)));
    put(c,iron?r.axe:r.spear,tool);
}
void archer(Canvas c,Art&r,Motion m,T body,bool layer){
    double pull=1,angle=0;
    P hand={333,-367},back={128,-367};
    bool loaded=!m.attack||m.n>=5;
    if(m.walk){
        hand={100+21*cos(m.phase),-191+m.y};angle=77+2*sin(m.phase);pull=0;loaded=false;
        back={-2-29*cos(m.phase),-215+m.y};
    }else if(m.attack){
        pull=key(m.t,{1,0,.03,0,0,.04,.45,.83,1});
        hand={key(m.t,{333,343,312,258,233,234,266,306,333}),key(m.t,{-367,-362,-350,-332,-325,-332,-347,-360,-367})};
        angle=key(m.t,{0,3,7,17,21,21,10,3,0});
        back={key(m.t,{128,26,-86,-19,77,166,0,0,0}),key(m.t,{-367,-404,-446,-473,-425,-359,0,0,0,0})};
    }else if(m.death){
        hand=mix(hand,{85,-67},m.fall);angle=m.fall*90;pull=max(0.,1-m.t*4);loaded=m.n<2;
        back=mix(back,{81,-55},m.fall);
    }else{
        hand=pt(body,hand);angle=m.lean+14*m.hit;pull-=.5*m.hit;
    }
    T bow=at(hand,{900,377},angle,1.29,1.29);
    P nock={846-105*pull,377};
    if(!m.walk&&!m.death&&(!m.attack||m.n>=5))back=pt(bow,nock);
    P far=pt(body,{74,-330}),wrist=pt(bow,{874,412});
    P elbow=mix(far,wrist,.49);elbow.y+=12;
    if(layer||!m.attack){
        arm(c,r,far,elbow,wrist,1,true);
        auto drawBow=[&]{
            T up=join(bow,pivot({905,364},(1-pull)*10)),low=join(bow,pivot({901,438},-10*(1-pull)));
            for(P tip:{pt(up,{809,169}),pt(low,{817,563})}){
                line(c,tip,pt(bow,nock),6,0x231522);line(c,tip,pt(bow,nock),3.3,0xedc09b);
            }
            line(c,pt(bow,{901,357}),pt(bow,{901,447}),31,0x37202b);
            put(c,r.upper,up);put(c,r.lower,low);
            if(loaded)put(c,r.arrow,join(bow,move(nock.x-741,0)));
            put(c,r.grip,bow);
        };
        drawBow();
        if(layer)return;
    }
    put(c,m.walk?r.profile[1]:r.torso[1],join(body,at({0,-206},{774,m.walk?815.:312.},0,1.43,1.43)));
    if(m.attack&&m.n>=3&&m.n<5)
        put(c,r.arrow,at(back,{741,377},m.n==3?50:34,1.29,1.29));
    P shoulder=pt(body,{-86,-338});
    P knuckle={back.x-46,back.y+25};
    elbow={min(shoulder.x-28,knuckle.x-44),shoulder.y+41};
    if(m.walk||m.death)elbow=mix(shoulder,knuckle,.55);
    if(m.death)elbow.y+=52*m.fall;
    if(m.attack)elbow={key(m.t,{-10,-113,-176,-161,-86,4,-21,-16,-10}),
                      key(m.t,{-271,-259,-372,-393,-251,-292,-277,-267,-271})};
    arm(c,r,shoulder,elbow,knuckle,1);
    put(c,r.pull,at(back,{740,377},m.walk?-32:0,1.19,1.19));
}
void mage(Canvas c,Art&r,int id,Motion m,T body){
    int i=id-3;
    double s=i?.91:1.13;
    double cast=(m.heal||m.attack)?key(m.t,{0,-.26,-.43,.34,1,.91,.69,.32,0}):0;
    double stride=m.walk?cos(m.phase):0;
    P shoulder=pt(body,{59,-284}),grip=pt(body,{186+22*stride+41*cast,-310-73*cast-9*stride});
    double angle=m.lean+(m.heal?-18:27)*cast+4*stride-11*m.hit;
    if(m.death){grip=mix({173,-282},{134,-47},m.fall);angle=87*m.fall;}
    T staff=at(grip,i?P{1044,432}:P{1338,385},angle,s,s);
    arm(c,r,shoulder,mix(shoulder,grip,.55),grip,0);
    T coat=join(body,at({0,-201},i?P{873,527}:P{1167,461},0,s,s));
    if(m.walk)put(c,r.mageSide[i],join(body,at({0,-217},{488,430},0,.83,.83)));
    else put(c,r.mageBody[i],coat);
    put(c,r.staff[i],staff);
    P orb=i?P{1080,197}:P{1369,200};
    double lift=6*sin(m.phase)-cast*32;
    if(!m.death||m.n<6){
        T crystal=join(staff,at({orb.x,orb.y+lift},orb,0,1+cast*.23,1+cast*.23));
        put(c,r.gem[i],crystal);
        if(i==0){
            for(P offset: {P{-44,-14},P{28,-45},P{44,9}}){
                P pos={orb.x+offset.x,orb.y+offset.y+5*sin(m.phase+offset.x)};
                put(c,r.gem[i],join(crystal,at(pos,orb,offset.x*.4,.18,.22)));
            }
        }
    }
    P hand=pt(body,{-39-19*stride+93*cast,-246-24*cast+9*stride});
    P sleeve=pt(body,{-93,-292});
    if(!m.walk&&!m.death){
        P base=pt(coat,i?P{821,449}:P{1115,422});
        line(c,base,{base.x+4,base.y-4},109,i==2?0x2a2338:0x241322);
    }
    if(!m.death){
        line(c,sleeve,hand,65,0x211422);
        put(c,r.sleeve[i],segment(sleeve,hand,i?P{718,510}:P{1028,460},i?P{770,434}:P{1068,393},1.28));
    }
    if(!m.death)put(c,r.palm[i],at(hand,i?P{823,453}:P{1117,421},m.lean-24*cast,s,s));
    if(cast>0){
        P center=pt(staff,{orb.x,orb.y+lift});
        int color=i==1?0xff731c:i==2?0x65ccff:0xa4be8b;
        for(int p=0;p<9;p++){
            double a=p*2*M_PI/9+m.t*3,rad=(43+fmod(p*31+m.t*125,61))*cast;
            P u={center.x+cos(a)*rad,center.y+sin(a)*rad};
            line(c,u,{u.x+cos(a)*9,u.y+sin(a)*9},7,color,cast);
        }
    }
}
void rider(Canvas c,Art&r,Motion m){
    static Piece mount=cut(r.base,{{1630,375},{1744,374},{1828,300},{1983,255},{2161,279},{2151,508},{2037,488},{1990,470},{1928,539},{1854,532},{1789,565},{1699,504},{1631,531},{1565,535},{1603,451}});
    static Piece tail=cut(r.base,{{1420,406},{1598,361},{1666,390},{1605,448},{1532,526},{1480,619},{1420,592}});
    static Piece man=cut(r.base,{{1492,47},{1889,47},{1871,208},{1854,261},{1861,311},{1826,363},{1771,376},{1771,466},{1688,469},{1695,382},{1621,374},{1503,342}});
    static Piece sword=cut(r.base,{{1867,242},{1889,190},{1951,50},{2052,63},{2017,223},{1971,262},{1937,288},{1886,283}});
    static Piece upper=cut(r.base,{{1560,440},{1697,423},{1683,511},{1557,560},{1534,554}});
    static Piece shin=cut(r.base,{{1535,541},{1611,520},{1580,604},{1510,623}});
    static Piece paw=cut(r.base,{{1511,602},{1550,593},{1610,617},{1610,644},{1511,644}});
    double run=m.walk?sin(2*m.phase):0,fall=m.fall;
    T body=at({42*m.power-32*m.hit,-216+run*13+108*fall+m.y*.33},{1780,435},-8*m.power+3*run+12*fall,1.08,1.08);
    for(int i=0;i<4;i++){
        bool fore=i%2,far=i<2;
        double phase=fmod(m.phase/M_PI+(fore==far?0:1),2.),u=max(0.,phase-1);
        P hip=pt(body,{fore?1911.:1649.,461});
        double x=(fore?147:-139)+(far?35:-35);
        if(m.walk)x+=(phase<=1?110-220*phase:key(u,{-110,-118,-75,-12,60,104,110}));
        P foot={x+(fore?55:-72)*fall,-31-(m.walk?sin(M_PI*u)*66:0.)};
        P joint=mix(hip,foot,.47);joint.x+=(fore?1:-1)*(26+32*sin(M_PI*u));
        line(c,hip,joint,61,0x23162a);line(c,joint,foot,41,0x342333);
        put(c,upper,segment(hip,joint,{1648,472},{1571,528},fore?-.9:.91));
        put(c,shin,segment(joint,foot,{1584,539},{1541,605},.94));
        put(c,paw,at(foot,{1543,611},0,1,.91));
        if(far){line(c,joint,foot,33,0x312032,.51);}
    }
    put(c,tail,join(body,pivot({1632,396},9*sin(m.phase)+12*m.power)));
    put(c,mount,body);
    T seat=join(body,pivot({1740,376},-3*run+18*m.power+61*fall));
    put(c,man,seat);
    P shoulder=pt(seat,{1831,258});
    P hand=pt(seat,{1921+55*m.power,254+51*m.power-10*run});
    arm(c,r,shoulder,mix(shoulder,hand,.63),hand,0);
    put(c,sword,at(hand,{1923,252},m.power*67-9*run+90*fall,1.08,1.08));
}
Image render(Art&r,int id,string act,int n,int count,bool layer=false){
    auto c=context(W,H);CGContextSetLineCap(c,kCGLineCapRound);
    CGContextTranslateCTM(c,X,Y);CGContextScaleCTM(c,-1,1);
    Motion m(act,n,count);
    if(id==1&&m.attack)m.x=m.y=m.lean=0;
    T body=at({m.x,-192+m.y},{0,-192},m.lean);
    if(id==6)rider(c,r,m);
    else{
        if(!layer)legs(c,r,m,id,body);
        if(id==1)archer(c,r,m,body,layer);
        else if(id<3)fighter(c,r,id,m,body);
        else mage(c,r,id,m,body);
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
int main(int argc,char**argv){@autoreleasepool{
    Art r;NSString *folder=[NSString stringWithUTF8String:argv[1]];
    bool check=argc>2;
    auto review=context(1600,7*226);
    CGContextSetRGBFillColor(review,.168,.08,.205,1);CGContextFillRect(review,CGRectMake(0,0,1600,1582));
    for(int id=0;id<7;id++){
        NSString* dir=[folder stringByAppendingFormat:@"/%s",names[id].c_str()];
        [[NSFileManager defaultManager]createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        bool magic=id>=3&&id<=5;
        int col=0;
        for(string act:{"idle","walk","attack01","hurt","death","block","heal","bow_arm"}){@autoreleasepool{
            if((act=="heal"&&!magic)||(act=="bow_arm"&&id!=1))continue;
            int cols=act=="walk"?4:3,count=act=="walk"?16:act=="hurt"?6:9;
            vector<Image> frames;
            int half=0,above=0,below=0;
            for(int n=0;n<count;n++){
                bool sample=n==(act=="walk"?3:act=="attack01"?4:act=="death"?8:act=="hurt"?2:0);
                if(check&&string(argv[2])!="verify"&&(!sample||col>=5))continue;
                auto im=render(r,id,act=="bow_arm"?"attack01":act,n,count,act=="bow_arm");
                if(sample&&col<5){
                    T tr=at({col*320.+148,id*226.+204},{X,Y},0,-.274,.274);
                    if(id==1&&act=="attack01"){
                        auto layer=render(r,id,act,n,count,true);paint(review,layer,tr);CGImageRelease(layer);
                    }
                    paint(review,im,tr);col++;
                }
                frames.push_back(im);
                if(check&&string(argv[2])!="verify")save(im,[dir stringByAppendingFormat:@"/%s.png",act.c_str()]);
                auto data=CGDataProviderCopyData(CGImageGetDataProvider(im));auto p=CFDataGetBytePtr(data);
                for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(p[(y*W+x)*4+3]>16){
                    half=max(half,abs(x-X)+1);above=max(above,Y-y);below=max(below,y-Y);
                }
                CFRelease(data);
            }
            if(check){if(below>45||half>=X||above>=Y)printf("%s %s %d %d %d\n",names[id].c_str(),act.c_str(),half,above,below);for(auto im:frames)CGImageRelease(im);continue;}
            printf("%s %s %d above %d below %d\n",names[id].c_str(),act.c_str(),half,above,below);fflush(stdout);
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
