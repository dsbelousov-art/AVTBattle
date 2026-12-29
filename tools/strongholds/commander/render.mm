// Run from this directory. Source coordinates are 1:1, facing left.
#include "../sprite_canvas.h"
constexpr int W=1152,H=960,X=576,Y=862;
Image source;
Image part(initializer_list<P> polygon){
    Canvas c=context(576,780);
    CGContextAddLines(c,polygon.begin(),polygon.size());CGContextClosePath(c);CGContextClip(c);
    paint(c,source);
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
struct Rig {
    Image head=part({{230,324},{259,324},{259,294},{236,264},{236,230},{247,201},{265,201},{273,183},{296,177},{300,168},{345,168},{345,178},{380,178},{395,164},{399,190},{424,195},{435,209},{453,209},{465,203},{465,229},{453,243},{478,252},{496,236},{502,274},{488,281},{488,302},{474,320},{434,307},{419,337},{386,359},{374,389},{362,411},{356,439},{327,441},{326,416},{311,421},{303,456},{274,461},{260,417},{235,413},{227,393}});
    Image fur=part({{361,385},{380,360},{417,338},{429,306},{451,328},{486,328},{506,307},{522,310},{524,350},{548,366},{551,403},{574,412},{572,442},{542,470},{516,472},{531,494},{550,499},{565,526},{557,531},{571,564},{560,566},{554,592},{509,534},{470,524},{431,441},{396,448},{373,435}});
    Image train=part({{433,493},{504,513},{550,577},{570,686},{537,710},{491,732},{475,657}});
    Image tail=part({{157,528},{216,541},{181,654},{199,709},{166,716},{147,713},{142,733},{115,733},{109,687},{101,682},{108,642},{124,615},{114,610},{119,583},{141,574}});
    Image left=part({{200,621},{292,629},{288,707},{279,730},{279,769},{164,769},{165,735},{198,706}});
    Image right=part({{389,643},{475,630},{487,723},{495,738},{495,769},{392,769},{390,731},{403,710}});
    Image skirt=part({{243,539},{285,539},{299,558},{304,589},{321,608},{365,611},{374,630},{410,625},{420,594},{449,582},{488,650},{384,668},{383,700},{287,700},{287,664},{184,651},{207,593}});
    Image chest=part({{268,404},{417,399},{441,471},{396,478},{366,494},{344,524},{315,524},{273,490},{255,449}});
    Image axe=part({{14,360},{27,359},{25,337},{40,329},{48,303},{60,303},{69,315},{85,315},{85,294},{77,293},{78,272},{96,267},{106,250},{138,237},{141,230},{192,230},{192,246},{171,255},{163,274},{164,314},{177,325},{200,333},{219,341},{218,361},{188,370},{177,389},{186,403},{206,419},{183,459},{158,440},{120,438},{99,465},{109,515},{87,515},{58,500},{38,478},{14,435}});
    Image shaft=part({{258,476},{322,533},{304,555},{249,499}});
    Image knob=part({{384,585},{410,596},{402,625},{378,629},{365,614},{366,600}});
    Image farHand=part({{153,469},{179,455},{192,432},{217,424},{242,430},{259,452},{260,481},{249,489},{239,511},{228,537},{195,542},{158,525}});
    Image nearArm=part({{304,550},{324,535},{343,530},{369,496},{393,478},{428,464},{453,482},{459,519},{443,541},{415,555},{373,583},{360,605},{332,605},{306,587}});
    Image armor=readPNG(@"underlay.png");
};
struct Pose {
    double x=0,y=0,lean=0,look=0,fly=0,angle=0,dx=0,dy=0;
};
constexpr int ink=0x21121d;
void arm(Canvas c,P shoulder,P hand,int side){
    P elbow={(shoulder.x+hand.x)*.5+side*24,(shoulder.y+hand.y)*.5+36};
    CGContextSetLineCap(c,kCGLineCapRound);
    for(auto [width,col]: vector<pair<int,int>>{{88,ink},{70,0x964f37},{51,0xe39a60},{32,0xffd498}})
        line(c,shoulder,elbow,width,col);
    for(auto [width,col]: vector<pair<int,int>>{{80,ink},{67,0x5c3025},{44,0x985032},{22,0xc57844}})
        line(c,elbow,hand,width,col);
}
struct Bounds{int l,t,r,b;};
Bounds bounds;
// The profile drawing and its separate left-facing boot share one source sheet.
// Advance the supporting sole 220 px per half-cycle, matching UnitView's stride.
void march(Canvas c,double phase){
    static Image sheet=readPNG(@"profile.png");
    static Image torso=CGImageCreateWithImageInRect(sheet,CGRectMake(0,0,1050,1030));
    static Image leg=CGImageCreateWithImageInRect(sheet,CGRectMake(1080,640,300,410));
    static Image farLeg=[](){
        auto shade=context(300,410);
        paint(shade,leg);
        CGContextSetBlendMode(shade,kCGBlendModeSourceAtop);
        CGContextSetRGBFillColor(shade,.08,.03,.13,.28);
        CGContextFillRect(shade,CGRectMake(0,0,300,410));
        auto image=CGBitmapContextCreateImage(shade);
        CGContextRelease(shade);
        return image;
    }();
    const double cycle=phase/halfTurn;
    double bob=key(fmod(cycle,1.),{0,7,3,-5,-11,-13,-10,-4,0});
    for(int s:{-1,1}){
        double q=fmod(cycle+(s>0?1:0),2.);
        double u=max(0.,q-1);
        double offset=q<=1 ? -110+220*q : key(u,{110,122,103,63,8,-51,-94,-115,-110});
        double lift=key(u,{0,10,31,45,47,38,25,11,0});
        // Land on the heel, roll over the flat sole, then pivot on the toe.
        double angle=q<=1 ? key(q,{11,2,0,0,0,0,0,-6,-17}) :
                           key(u,{-17,-29,-32,-21,-8,3,11,14,11});
        double footX=339+s*12+offset,ground=769-(s<0?8:0)-lift;
        double contact=angle>0?43:-76;
        T foot=join(move(footX,ground),pivot({contact,0},angle));
        T shin=join(foot,join(CGAffineTransformMakeScale(.55,.55),move(-157,-384)));
        // The leg folds around the ankle. Preserve the angle of the sole.
        P ankle=pt(shin,{155,323});
        P knee=bendJoint({332+s*25.,541+bob},ankle,109,-1);
        double rot=atan2(ankle.y-knee.y,ankle.x-knee.x)*180/halfTurn-90;
        T calf=join(move(ankle.x,ankle.y),join(pivot({0,0},rot),
            join(CGAffineTransformMakeScale(.55,hypot(ankle.x-knee.x,ankle.y-knee.y)/253.),move(-155,-323))));
        P hip={332+s*25.,541+bob};
        P bend={(hip.x+knee.x)*.5-12-lift*.65,(hip.y+knee.y)*.5};
        CGContextSetLineCap(c,kCGLineCapRound);
        for(auto [width,tone]: vector<pair<int,int>>{{87,ink},{66,0x4c303e},{37,0x623b4b}}){
            line(c,hip,bend,width,tone);
            line(c,bend,knee,width,tone);
        }
        Image piece=s<0?farLeg:leg;
        auto lower=CGImageCreateWithImageInRect(piece,CGRectMake(0,0,300,343));
        auto boot=CGImageCreateWithImageInRect(piece,CGRectMake(0,288,300,122));
        paint(c,lower,calf);paint(c,boot,join(shin,move(0,288)));
        CGImageRelease(lower);CGImageRelease(boot);
    }
    // The hem follows the pelvis, the axe and shoulders counter-rotate.
    T hips=join(move(334+4*sin(phase),536+bob),CGAffineTransformMakeScale(.535,.535));
    T base=join(hips,move(-550,-746));
    T upper=join(base,pivot({551,704},-2+1.5*sin(phase-.45)));
    CGContextSaveGState(c);
    CGContextConcatCTM(c,join(base,pivot({531,700},-2.8*cos(phase))));
    CGContextClipToRect(c,CGRectMake(0,690,1050,340));
    paint(c,torso);
    CGContextRestoreGState(c);
    CGContextSaveGState(c);
    CGContextConcatCTM(c,upper);
    P seam[]={{0,0},{1050,0},{1050,828},{878,828},{730,681},{585,914},{442,858},{366,743},{0,742}};
    CGContextAddLines(c,seam,9);CGContextClosePath(c);CGContextClip(c);
    paint(c,torso);
    CGContextRestoreGState(c);
}
Image finish(Canvas c,string act,int n){
    auto bytes=(uint32_t*)CGBitmapContextGetData(c);
    int l=W,rgt=0,top=H,b=-1;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(bytes[y*W+x]>>24){
        l=min(l,x);rgt=max(rgt,x);top=min(top,y);b=max(b,y);
    }
    bounds={l,top,rgt,b};
    printf("%s %d: %d %d %d %d\n",act.c_str(),n,l,top,rgt,b);
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
Image render(Rig &r,string act,int n,int count){
    auto c=context(W,H);
    CGContextTranslateCTM(c,X-330,Y-769);
    double t=n/double(count-1),phase=n*2*halfTurn/count;
    bool death=act=="death",swing=act=="attack01",slam=act=="aoe";
    Pose p;
    if(act=="walk"){
        march(c,phase);
        return finish(c,act,n);
    }
    if(act=="idle"){
        p.y=-4*(1-cos(phase));p.look=-1.3*sin(phase);p.fly=1.5*sin(phase);
    }else if(swing || slam){
        p.x=key(t,{0,20,39,10,-54,-61,-32,-14,0});
        p.y=key(t,{0,10,-25,-22,27,42,18,8,0});
        p.lean=key(t,{0,5,11,0,-12,-15,-7,-3,0});
        p.look=-p.lean*.6;p.fly=-p.lean;
        p.angle=slam?key(t,{0,9,116,43,-54,-59,-57,-25,0}):key(t,{0,7,111,39,-25,-51,-46,-22,0});
        p.dx=key(t,{0,10,156,-52,-68,-35,-16,-4,0});
        p.dy=key(t,{0,-33,-173,-133,20,55,24,17,0});
    }else if(act=="hurt"){
        p.x=key(t,{14,48,25,6,0});p.lean=key(t,{4,12,6,1,0});p.look=p.lean*.65;p.angle=-p.lean*1.35;
    }else if(death){
        p.x=key(t,{0,38,21,-4,-30,-44,-46,-46,-46});
        p.y=key(t,{0,2,46,74,60,29,-1,2,-1});
        p.lean=key(t,{0,9,2,-13,-35,-62,-82,-76,-82});
        p.look=key(t,{0,6,-14,-19,-19,-7,4,0,4});
        p.fly=key(t,{0,-5,1,4,10,19,7,9,8});
    }else{
        double power=sin(halfTurn*t);
        p.y=key(t,{0,25,-25,-22,0});p.lean=6*power;p.look=-p.lean+9*power;
        p.angle=(act=="summon"?47:-25)*power;
        p.dy=(act=="summon"?-145:25)*power;p.dx=-27*power;
        p.fly=12*power;
    }
    T body=join(move(p.x,p.y),pivot({332,530},p.lean));
    T hips=join(move(p.x*.65,p.y),pivot({332,540},p.lean*.6));
    if(death){
        body=join(move(0,key(t,{0,0,0,0,-12,8,47,37,47})),body);
        hips=join(move(key(t,{0,0,0,33,60}),key(t,{0,0,0,30,44})),hips);
    }
    paint(c,r.train,join(hips,pivot({465,503},-p.fly)));
    T tail=join(hips,pivot({203,531},-p.fly*.5));
    if(death) tail=join(move(key(t,{0,0,0,82,117}),key(t,{0,0,-48,-127,-133})),tail);
    line(c,pt(tail,{184,579}),pt(hips,{264,551}),66,ink);
    line(c,pt(tail,{179,620}),pt(hips,{258,586}),46,0x382938);
    paint(c,r.tail,tail);
    for(int s:{-1,1}){
        double x=s<0? -max(0.,-p.x)*.55:0, y=0, rot=0;
        if(death){
            x=key(t,{0,0,35,32,12})+s*10+(s<0?key(t,{0,0,35,78,100}):0);
            y=key(t,{0,0,-9,-14,-13});rot=key(t,{0,0,-48,-76,-83});
        }
        P knee={s<0?245.:432.,655};
        P boot={knee.x+x,knee.y+y};
        T shin=join(move(x,y),pivot({knee.x,703},rot));
        line(c,pt(hips,{knee.x,561}),boot,79,ink);
        line(c,pt(hips,{knee.x,561}),boot,59,0x64362f);
        paint(c,s<0?r.left:r.right,shin);
    }
    // Only the newly revealed belt and mail behind the original hands use the underlay.
    CGContextSaveGState(c);CGContextConcatCTM(c,hips);
    CGContextClipToRect(c,CGRectMake(193,392,288,285));
    paint(c,r.armor,join(move(10,203),CGAffineTransformMakeScale(.55,.475)));
    CGContextRestoreGState(c);
    paint(c,r.skirt,hips);
    paint(c,r.chest,body);
    T weapon=join(move(p.x+p.dx,p.y+p.dy),pivot({279,519},p.angle));
    if(death){
        double a=key(t,{0,-12,-28,-39,-44,-41,-43,-43,-43});
        weapon=join(move(key(t,{0,-7,-53,-111,-129}),key(t,{0,10,87,136,127,137,137,137,137})),pivot({279,519},a));
    }
    T far=weapon,near=weapon;
    if(death && n>=3){
        far=join(body,move(20,35));near=join(body,move(5,43));
    }
    if(!death || n<3) {
        P b=pt(far,{208,503});
        P u=pt(body,{259,461});
        if(hypot(b.x-u.x,b.y-u.y)>92)arm(c,u,b,-1);
        else line(c,u,b,56,0x3f2022);
    }
    P anchor=pt(body,{414,476}),wrist=pt(near,{336,568});
    double reach=hypot(anchor.x-wrist.x,anchor.y-wrist.y);
    if(reach>149) arm(c,anchor,wrist,1);
    else line(c,anchor,wrist,65,0x683328);
    paint(c,r.fur,join(body,pivot({423,431},p.fly*.35)));
    paint(c,r.head,join(body,pivot({330,404},p.look)));
    if((swing||slam) && (n==3||n==4)){
        for(int j=0;j<68;j++){
            double a=(n==3?252:201)+j;
            auto at=[&](double angle){return P{241+371*cos(angle*halfTurn/180),441+371*sin(angle*halfTurn/180)};};
            line(c,at(a),at(a+1),(68-j)*.37,0xffc15e,.8);
            line(c,at(a),at(a+1),(68-j)*.17,0xfff9d6);
        }
    }
    CGContextSaveGState(c);CGContextConcatCTM(c,weapon);
    line(c,{158,405},{387,607},38,ink);
    line(c,{158,405},{387,607},22,0x875238);
    paint(c,r.axe);paint(c,r.shaft);paint(c,r.knob);
    CGContextRestoreGState(c);
    paint(c,r.farHand,far);
    P hand=pt(near,{336,568}),shoulder=pt(body,{420,496});
    double angle=atan2(hand.y-shoulder.y,hand.x-shoulder.x)*180/halfTurn-139.4;
    paint(c,r.nearArm,join(move(hand.x-336,hand.y-568),pivot({336,568},angle)));
    if(slam && n>=4 && n<=6){
        for(int side:{-1,1}) for(int j=0;j<5;j++){
            double x=260+side*(230+85*(n-4)-41*j);
            line(c,{x,762},{x+side*24,746.-(7-n)*(j+1)*8},13,0xffb33a);
            line(c,{x,762},{x+side*24,746.-(7-n)*(j+1)*8},5,0xfff6b6);
        }
    }
    if((act=="summon"||act=="enrage")&&n>0&&n<count-1)
        for(int s:{-1,1})for(int j=0;j<5;j++){
            double x=320+s*(269+49*sin(j*4+phase)),y=728.-fmod(111*j+t*542,546.);
            line(c,{x,y},{x,y-32},8,act=="summon"?0xffde80:0xf85a20);
            if(act=="summon")line(c,{x-13,y-16},{x+13,y-16},6,0xfff8ca);
        }
    return finish(c,act,n);
}
int main(int argc,char**argv){@autoreleasepool{
    source=readPNG(@"original.png"); Rig rig;
    NSString* output=[NSString stringWithUTF8String:argv[1]];
    for(string act:{"idle","walk","attack01","aoe","hurt","enrage","summon","death"}){
        int count=act=="walk"?16:act=="hurt"?6:9;
        vector<Image> images;
        int half=0,above=0;
        for(int i=0;i<count;i++){
            auto im=render(rig,act,i,count);
            save(im,[NSString stringWithFormat:@"%s/%s%d.png",argv[1],act.c_str(),i]);images.push_back(im);
            half=max({half,X-bounds.l,bounds.r-X+1});
            above=max(above,Y-bounds.t);
            assert(bounds.l>0 && bounds.r<W-1 && bounds.t>0 && bounds.b<H-1);
        }
        int cols=act=="walk"?4:3;
        // A common baseline 100 px from the bottom across all actions.
        int w=(2*half+31)/16*16,h=(above+123)/16*16;
        auto atlas=context(w*cols,h*(count/cols));
        for(int i=0;i<count;i++){
            int u=(i%cols)*w,v=(i/cols)*h;
            CGContextSaveGState(atlas);
            CGContextClipToRect(atlas,CGRectMake(u,v,w,h));
            paint(atlas,images[i],move(u+w/2-X,v+h-100-Y));
            CGContextRestoreGState(atlas);CGImageRelease(images[i]);
        }
        auto sheet=CGBitmapContextCreateImage(atlas);
        save(sheet,[output stringByAppendingFormat:@"/%s.png",act.c_str()]);
        CGImageRelease(sheet);CGContextRelease(atlas);
    }
}}
