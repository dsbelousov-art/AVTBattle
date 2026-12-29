#include "../sword_cut.h"

// All joints are in the concept's pixel coordinates, soles at y=764.
constexpr int X=710,Y=890,W=1320,H=1240,ink=0x1b0e1b;
T at(P dst,P src,double angle=0,double sx=1,double sy=1){
    return join(move(dst.x,dst.y),join(pivot({0,0},angle),
        join(CGAffineTransformMakeScale(sx,sy),move(-src.x,-src.y))));
}
Image cut(Image sheet,initializer_list<P> outline,bool shade=false){
    auto c=context(1774,887);
    CGContextAddLines(c,outline.begin(),outline.size());
    CGContextClosePath(c);CGContextClip(c);paint(c,sheet);
    if(shade){
        CGContextSetBlendMode(c,kCGBlendModeSourceAtop);
        CGContextSetRGBFillColor(c,.08,.04,.12,.32);
        CGContextFillRect(c,CGRectMake(0,0,1774,887));
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
struct Rig {
    Image art=readPNG(@"../../../docs/chaos/concepts/grips_and_boots/frontier.png");
    Image parts=readPNG(@"parts.png");
    Image head=cut(art,{{178,257},{232,226},{254,184},{285,162},{325,154},{371,170},{402,204},{420,259},{456,301},{456,325},{412,330},{454,352},{397,359},{338,414},{266,414},{203,380},{240,343},{241,310},{180,283}});
    Image tunic=cut(art,{{245,359},{374,379},{330,469},{329,545},{384,637},{363,670},{337,718},{280,675},{277,647},{173,625},{203,582},{185,563},{213,519},{239,519}});
    Image body=cut(parts,{{197,11},{570,11},{570,577},{508,672},{454,652},{412,705},{383,647},{339,678},{333,655},{208,657}});
    Image chest=cut(parts,{{244,395},{375,373},{460,322},{556,345},{542,572},{508,672},{454,652},{412,705},{383,647},{339,678},{333,655},{208,657}});
    Image shield=cut(parts,{{726,196},{1115,196},{1115,702},{726,702}});
    Image blade=cut(parts,{{1300,0},{1540,0},{1540,516},{1300,516}});
    Image loose=cut(parts,{{1300,0},{1540,0},{1540,334},{1300,334}});
    Image boots[2];
    Rig(){
        for(int i=0;i<2;i++)boots[i]=cut(parts,{{1290,530},{1544,530},{1544,865},{1290,865}},i==0);
    }
};
void limb(Canvas c,P a,P b,bool leather=false){
    line(c,a,b,85,ink);
    line(c,a,b,68,leather?0x603329:0xab6438);
    line(c,{a.x,a.y-7},{b.x,b.y-7},41,leather?0x975434:0xe9a95c);
}
Image render(Rig&r,string act,int n,int count){
    auto c=context(W,H);
    CGContextTranslateCTM(c,X-320,Y-764);
    CGContextSetLineCap(c,kCGLineCapRound);
    double t=n/double(count-1),phase=n*2*M_PI/count;
    bool walk=act=="walk",death=act=="death",attack=act=="attack01";
    double dx=0,dy=0,lean=0,nod=0,angle=-26,tilt=-5,turn=.76;
    P hand={145,460},guard={445,504};
    if(walk){
        dy=key(fmod(phase/M_PI,1.),{0,7,2,-7,-13,-10,0});
        lean=-4+sin(2*phase);
        hand={133+46*cos(phase),456+12*sin(phase)};
        angle=-34+9*cos(phase);
        guard={307-30*cos(phase),504+7*sin(phase)};
        tilt=3*sin(phase);turn=.62;
    }else if(act=="idle"){
        dy=-5*(1-cos(phase));nod=1.5*sin(phase);
    }else if(attack){
        SwordCut cut(t);
        dx=cut.dx;dy=cut.dy;lean=cut.lean;
        hand=cut.hand;angle=cut.angle;
        guard.x+=key(t,{0,-62,-90,10,26,10,0});
        tilt+=key(t,{0,-12,-5,19,0});
    }else if(act=="block"){
        double push=key(t,{0,.61,1,1,.87,.94,.88,.48,0});
        dx=-32*push;dy=33*push;lean=-5*push;
        guard={445-239*push,504-93*push};
        turn+=.20*push;tilt+=13*push;
        hand.x+=60*push;angle+=16*push;
    }else if(act=="hurt"){
        double hit=key(t,{0,1,.78,.34,.1,0});
        dx=48*hit;dy=19*hit;lean=11*hit;nod=9*hit;
        tilt=tilt-24*hit;angle-=36*hit;
    }else if(death){
        dx=key(t,{0,34,49,32,12,8,4,0,0});
        dy=key(t,{0,-9,32,51,59,68,66,74,72});
        lean=key(t,{0,8,1,-9,-18,-38,-64,-86,-88});
        nod=key(t,{0,7,-14,-20,-11,0,0});
    }
    T torso=join(move(dx,dy),pivot({320,540},lean));
    // A planted foot travels 220 source pixels relative to the hips.
    for(int i=0;i<2;i++){
        double x=i?442:198,y=764,roll=0,side=i?-1:1;
        if(walk){
            double q=fmod(phase/M_PI+i,2.),u=max(0.,q-1);
            x=320+(q<=1?-110+220*q:key(u,{110,122,103,63,8,-51,-94,-115,-110}));
            y-=key(u,{0,10,31,45,47,38,25,11,0})+(i?0:6);
            roll=q<=1?key(q,{11,2,0,0,0,0,0,-6,-17}):key(u,{-17,-29,-32,-21,-8,3,11,14,11});
            side=1;
        }else if(death){
            double fall=clamp((t-.18)*2.1,0.,1.);
            x+=(i?176:286)*fall;y-=72*fall;roll=-79*fall;side=1;
        }
        T foot=join(move(x,y),join(pivot({roll>0?42.:-73.,0},roll),at({0,0},{1426,838},0,.64*side,.62)));
        P knee=pt(foot,{1440,601}),hip=pt(torso,{i?374.:266.,551});
        if(attack){
            P ankle=pt(foot,{1426,780});
            P bent=bendJoint(hip,ankle,108,-1);
            double weight=key(t,{0,.45,.8,.93,1,1,.85,.39,0});
            knee={knee.x+weight*(bent.x-knee.x),knee.y+weight*(bent.y-knee.y)};
            double a=atan2(ankle.y-knee.y,ankle.x-knee.x)*180/M_PI-90;
            T shin=at(ankle,{1426,780},a,.64*side,hypot(knee.x-ankle.x,knee.y-ankle.y)/179.);
            limb(c,hip,knee,true);
            CGContextSaveGState(c);CGContextConcatCTM(c,shin);
            CGContextClipToRect(c,CGRectMake(1280,510,290,286));paint(c,r.boots[i]);CGContextRestoreGState(c);
            CGContextSaveGState(c);CGContextConcatCTM(c,foot);
            CGContextClipToRect(c,CGRectMake(1280,737,290,146));paint(c,r.boots[i]);CGContextRestoreGState(c);
        }else{limb(c,hip,knee,true);paint(c,r.boots[i],foot);}
    }
    P wrist=pt(torso,hand),elbow=pt(torso,{208,470});
    if(death && n>=3)wrist=pt(torso,{275,553});
    elbow.x+=.34*(wrist.x-145);
    elbow.y+=.4*(wrist.y-460);
    if(attack)elbow=pt(torso,SwordCut(t).elbow);
    if(death)elbow.y=min(elbow.y,714.);
    limb(c,pt(torso,{272,404}),elbow);
    limb(c,elbow,wrist,true);
    for(double f:{.34,.73}){
        P band={elbow.x+(wrist.x-elbow.x)*f,elbow.y+(wrist.y-elbow.y)*f};
        double a=atan2(wrist.y-elbow.y,wrist.x-elbow.x);
        line(c,{band.x-31*sin(a),band.y+31*cos(a)},{band.x+31*sin(a),band.y-31*cos(a)},12,0x4b2725);
    }
    T base=join(torso,at({326,534},{392,503},0,.74,.74));
    if(walk)paint(c,r.body,base);
    else{
        paint(c,r.chest,base);paint(c,r.tunic,torso);
        paint(c,r.head,join(torso,pivot({322,375},nod)));
    }
    T sword=at(wrist,{1416,388},angle+lean,.78,.78);
    if(death && n>=3){
        double u=(n-3)/5.;
        sword=at({129-139*u,key(u,{519,625,694,676,694,694})},{1416,388},
                 key(u,{-55,-71,-90,-85,-90,-90}),.78,.78);
        CGContextSaveGState(c);CGContextConcatCTM(c,sword);
        line(c,{1415,320},{1415,461},37,ink);
        line(c,{1415,320},{1415,461},22,0xab6537);
        line(c,{1415,462},{1415,464},46,0xe29d3b);
        paint(c,r.loose);CGContextRestoreGState(c);
    }else paint(c,r.blade,sword);
    if(attack && (n==4||n==5)){
        for(int j=0;j<57;j++){
            auto arc=[&](int i){double a=(angle+lean+57-i)*M_PI/180;return P{wrist.x+279*sin(a),wrist.y-279*cos(a)};};
            line(c,arc(j),arc(j+1),1+j*.29,0xffdb91,j*.015);
            line(c,arc(j),arc(j+1),1+j*.12,0xfff9cd);
        }
    }
    P center=pt(torso,guard);
    if(death){
        center={key(t,{445,458,439,418,387,362,322,295,288}),key(t,{504,499,538,585,620,658,705,697,714})};
        tilt=key(t,{-5,-15,0,14,16,8,0,-3,0});
    }
    P shoulder=pt(torso,{402,455});
    if(!death||n<5)limb(c,shoulder,center,true);
    double sy=death?key(t,{.69,.69,.69,.64,.50,.29,.19,.22,.19}):.69;
    paint(c,r.shield,at(center,{923,453},tilt+(death?0:lean),turn,sy));
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
int main(int argc,char**argv){@autoreleasepool{
    Rig rig;
    NSString* output=[NSString stringWithUTF8String:argv[1]];
    auto review=context(1600,1440);
    int row=0;
    for(string act:{"idle","walk","block","attack01","hurt","death"}){
        int count=act=="walk"?16:act=="hurt"?6:9;
        vector<Image> images;
        int half=0,above=0,below=0;
        for(int i=0;i<count;i++){
            Image im=render(rig,act,i,count);
            images.push_back(im);
            auto data=CGDataProviderCopyData(CGImageGetDataProvider(im));
            auto bytes=CFDataGetBytePtr(data);
            for(int y=0;y<H;y++)for(int x=0;x<W;x++)if(bytes[y*CGImageGetBytesPerRow(im)+4*x+3]>10){
                half=max(half,abs(x-X)+1);above=max(above,Y-y);below=max(below,y-Y);
            }
            CFRelease(data);
            save(im,[NSString stringWithFormat:@"%@/%s%d.png",output,act.c_str(),i]);
        }
        printf("%s: %d %d %d\n",act.c_str(),half,above,below);
        assert(half<X && half<670 && above<Y && below<100);
        for(int i=0;i<5;i++){
            paint(review,images[i*(count-1)/4],at({320.*i+175,240.*row+218},{X,Y},0,.26,.26));
        }
        row++;
        int cols=act=="walk"?4:3;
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
    save(CGBitmapContextCreateImage(review),[output stringByAppendingString:@"/review.png"]);
}}
