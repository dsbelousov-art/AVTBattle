#include "../sprite_canvas.h"

// All joints are in the concept's pixel coordinates, soles at y=734.
constexpr int X=710,Y=890,W=1420,H=1240;
T at(P dst,P src,double angle=0,double sx=1,double sy=1){
    return join(move(dst.x,dst.y),join(pivot({0,0},angle),
        join(CGAffineTransformMakeScale(sx,sy),move(-src.x,-src.y))));
}
Image cut(Image sheet,initializer_list<P> outline,bool shade=false){
    auto c=context(1536,1024);
    CGContextAddLines(c,outline.begin(),outline.size());
    CGContextClosePath(c);CGContextClip(c);paint(c,sheet);
    if(shade){
        CGContextSetBlendMode(c,kCGBlendModeSourceAtop);
        CGContextSetRGBFillColor(c,.08,.04,.12,.32);
        CGContextFillRect(c,CGRectMake(0,0,1536,1024));
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
double direction(P a,P b){return atan2(b.y-a.y,b.x-a.x)*180/M_PI;}
T segment(P a,P b,P u,P v,double width=1){
    return join(at(a,{0,0},direction(a,b),hypot(b.x-a.x,b.y-a.y)/hypot(v.x-u.x,v.y-u.y),width),
                at({0,0},u,-direction(u,v)));
}
// Bend on the selected side of the line joining the two constrained ends.
P hinge(P a,P b,double length,double side){
    double x=b.x-a.x,y=b.y-a.y,d=max(1.,hypot(x,y));
    double k=side*sqrt(max(0.,length*length-d*d*.25))/d;
    return {(a.x+b.x)*.5-y*k,(a.y+b.y)*.5+x*k};
}
// Round the overlap at each joint so the cut ends stay inside the trouser leg.
void trouser(Canvas c,Image piece,P a,P b,P start,P end,double radius){
    CGContextSaveGState(c);
    CGContextMoveToPoint(c,a.x,a.y);
    CGContextAddLineToPoint(c,b.x,b.y);
    CGContextSetLineWidth(c,2*radius);
    CGContextReplacePathWithStrokedPath(c);
    CGContextClip(c);
    paint(c,piece,segment(a,b,start,end));
    CGContextRestoreGState(c);
}
// Remove the flat review backdrop from the original hands and equipment.
// The generated underlayer has faint transparent spill outside the ink.
Image sprite(NSString *file,bool keyed){
    auto src=readPNG(file);
    int w=CGImageGetWidth(src),h=CGImageGetHeight(src);
    auto c=context(w,h);paint(c,src);
    auto p=(unsigned char*)CGBitmapContextGetData(c);
    for(int i=0;i<w*h;i++,p+=4){
        if(keyed?(abs(p[0]-43)+abs(p[1]-20)+abs(p[2]-52)<15):p[3]<155)memset(p,0,4);
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);CGImageRelease(src);return im;
}
struct Rig{
    Image art=sprite(@"../../../docs/chaos/concepts/archer_left_handed.png",true);
    Image base=sprite(@"body.png",false);
    Image torso=cut(base,{{96,0},{730,0},{730,825},{566,777},{565,658},{534,665},{471,686},{445,657},{461,805},{413,846},{320,859},{335,727},{358,710},{270,681},{189,682},{106,616}});
    Image legs=cut(base,{{55,701},{251,647},{381,681},{467,653},{581,644},{571,710},{716,897},{719,982},{52,982}});
    Image profile=cut(base,{{790,0},{1510,0},{1510,846},{1169,778},{1150,680},{1134,661},{995,690},{978,665},{949,686},{843,700}});
    Image thigh=cut(base,{{206,705},{244,682},{345,721},{295,787},{190,751}});
    Image shaft=cut(base,{{883,745},{1019,761},{1010,856},{971,908},{894,877}});
    Image boot=cut(base,{{805,892},{896,855},{978,868},{999,971},{769,971}});
    Image upper=cut(art,{{78,320},{78,25},{218,25},{211,75},{201,78},{180,129},{133,224},{125,314},{115,320}});
    Image lower=cut(art,{{85,404},{125,402},{139,469},{186,557},{196,581},{213,625},{66,625}});
    Image grip=cut(art,{{84,347},{94,331},{114,330},{132,333},{150,347},{150,396},{120,405},{75,406}});
    Image fingers=cut(art,{{319,313},{343,303},{355,309},{366,321},{391,353},{378,387},{349,377},{339,364},{339,355},{319,354}});
    Image mantle=cut(base,{{458,347},{556,346},{631,406},{691,593},{657,775},{574,703},{560,597},{528,546},{509,571},{490,539},{464,422}});
    Image arm=cut(art,{{145,344},{212,342},{259,387},{262,424},{147,416}});
    Image sleeve=cut(art,{{206,344},{285,339},{317,350},{307,381},{256,437},{230,408}});
    Image arrow=cut(art,{{20,300},{66,301},{66,321},{270,321},{282,312},{321,311},{318,342},{279,342},{267,331},{65,330},{65,348},{20,348}});
};
P notch(double draw){return {151+189*draw,326};}
void bow(Canvas c,Rig&r,T pose,double draw,bool loaded){
    CGContextSaveGState(c);CGContextConcatCTM(c,pose);
    // The tips move forward on release. The string and nock share a pivot.
    double flex=(1-draw)*9;
    T up=pivot({104,284},-flex),down=pivot({105,406},flex);
    P a=pt(up,{201,73}),b=pt(down,{190,581}),nock=notch(draw);
    for(P tip:{a,b}){
        line(c,tip,nock,6,0x170f20);
        line(c,tip,nock,3,0xe6bf94);
    }
    line(c,{105,286},{105,405},28,0x231422);
    line(c,{105,286},{105,405},21,0x995033);
    line(c,{101,286},{101,400},5,0xd58443);
    CGContextSaveGState(c);CGContextClipToRect(c,CGRectMake(0,0,254,293));paint(c,r.upper,up);CGContextRestoreGState(c);paint(c,r.lower,down);
    if(loaded)paint(c,r.arrow,move(nock.x-340,0));
    paint(c,r.grip);
    CGContextRestoreGState(c);
}
void arm(Canvas c,Rig&r,P shoulder,P elbow,P wrist){
    line(c,shoulder,elbow,62,0x201227);
    line(c,shoulder,elbow,52,0x373453);
    paint(c,r.sleeve,segment(elbow,shoulder,{218,375},{293,374}));
    line(c,elbow,wrist,47,0x271323);
    line(c,elbow,wrist,38,0x8b442d);
    paint(c,r.arm,segment(wrist,elbow,{151,372},{237,377}));
}
enum Layer { Full, Body, BowArm };
Image render(Rig&r,string act,int n,int count,Layer layer=Full){
    auto c=context(W,H);CGContextTranslateCTM(c,X-403,Y-734);
    CGContextSetLineCap(c,kCGLineCapRound);
    double t=n/double(count-1),phase=n*2*M_PI/count;
    bool walk=act=="walk",death=act=="death",loaded=true;
    double dx=0,dy=0,lean=0,angle=0,draw=1;
    P hand={104,326},release={0,0};
    if(walk){
        dy=key(fmod(phase/M_PI,1.),{4,10,8,2,-2,-4,-2,1,4});
        lean=-5+sin(2*phase);
        // Carry the undrawn bow low by the grip, free arm counter-swings.
        hand={228+18*cos(phase),533+dy+3*sin(phase)};
        angle=-78+2*sin(phase);draw=0;loaded=false;
        release={355-29*cos(phase),475+dy+8*sin(phase)};
    }else if(act=="idle"){
        dy=-4*(1-cos(phase));hand.y+=dy;
    }else if(act=="attack01"){
        dx=key(t,{0,4,8,10,6,4,-4,-5,0});
        dy=key(t,{0,-4,1,9,12,10,4,-2,0});
        lean=key(t,{0,2,4,6,3,-2,-5,-3,0});
        hand={key(t,{104,95,109,137,155,158,138,110,104}),key(t,{326,318,330,358,385,395,376,339,326})};
        angle=key(t,{0,2,-4,-16,-23,-24,-17,-6,0});
        draw=key(t,{1,0,.05,0,0,.04,.32,.75,1});
        loaded=n>=5;
        if(n<5)release={key(t,{340,423,510,436,316,210,0,0,0}),key(t,{326,316,282,260,312,377,0,0,0})};
    }else if(act=="hurt"||act=="block"){
        double k=key(t,{0,.93,1,.6,.23,0});
        dx=24*k;dy=21*k;lean=9*k;
        hand={104+101*k,326+58*k};angle=-19*k;draw=1-.55*k;
    }else if(death){
        dx=key(t,{0,38,46,22,9,-18,-52,-76,-76});
        dy=key(t,{0,-8,25,52,65,54,38,25,25});
        lean=key(t,{0,10,3,-14,-27,-42,-62,-78,-79});
        hand={key(t,{104,154,175,166,193,245,297,303,307}),key(t,{326,373,423,452,513,586,651,662,671})};
        angle=key(t,{0,-13,-26,-41,-58,-72,-84,-89,-90});
        draw=max(0.,1-t*3);loaded=n<2;
        if(n>=2)release={key(t,{0,0,393,418,416,404,379,365,364}),key(t,{0,0,415,512,577,606,614,617,617})};
    }
    T torso=at({403+dx,508+dy},walk?P{1027,532}:P{402,532},lean,.615,.615);
    if(layer!=BowArm && (walk||death)){
        for(int i=0;i<2;i++){
            int step=(n+8*i)%16;
            double u=max(0,step-8)/8.;
            double x=403+(step<=8?-220+55.*step:key(u,{220,233,193,113,8,-97,-179,-221,-220}))*.5;
            double y=734-key(u,{0,12,39,66,73,60,37,14,0})*.5;
            double roll=step<=8?key(step/8.,{9,0,0,0,0,0,0,-3,-12}):key(u,{-12,-19,-22,-17,-8,0,6,10,9});
            P hip={403+(i?18:-18)*cos(phase),523+dy};
            if(death){
                double k=clamp((t-.18)*2.8,0.,1.);
                x=(i?520:283)+(i?83:206)*k;y=734-4*k;roll=-78*k;
                hip=pt(torso,{i?479.:332.,563});
            }
            T shoe=join(move(x,y),join(pivot({roll>0?31.:-73.,0},roll),at({0,0},{935,958},0,.615,.615)));
            P ankle=pt(shoe,{945,884});
            double bend=death?24:key(step/16.,{19,39,55,50,37,25,17,14,25,53,84,108,113,99,68,33,19})*.5;
            P knee=hinge(hip,ankle,hypot(.5*hypot(ankle.x-hip.x,ankle.y-hip.y),bend),1);
            if(death&&t>.33)knee={ankle.x-75,687};
            double f=54/max(60.,hypot(knee.x-ankle.x,knee.y-ankle.y));
            P cuff={ankle.x+f*(knee.x-ankle.x),ankle.y+f*(knee.y-ankle.y)};
            paint(c,r.shaft,segment(cuff,ankle,{966,779},{945,884},.61));
            paint(c,r.boot,shoe);
            trouser(c,r.thigh,knee,cuff,{285,699},{250,763},38);
            trouser(c,r.thigh,hip,knee,{285,699},{250,763},41);
        }
    }else if(layer!=BowArm)paint(c,r.legs,at({403,734},{402,958},0,.615,.615));
    T weapon=at(hand,{104,326},angle);
    P wrist=pt(weapon,{143,371});
    P back=release.x>0?release:pt(weapon,notch(draw));
    P shoulder=pt(torso,walk?P{1028,345}:P{303,344});
    if(layer!=Body)arm(c,r,shoulder,{(shoulder.x+wrist.x)*.5,(shoulder.y+wrist.y)*.5+7},wrist);
    if(layer==BowArm){
        bow(c,r,weapon,draw,loaded);
        auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
    }
    if(act=="attack01"&&n>=3&&n<5)
        paint(c,r.arrow,at(back,{340,326},n==3?-49:-33));
    if(walk)bow(c,r,weapon,draw,loaded);
    paint(c,walk?r.profile:r.torso,torso);
    P near=pt(torso,walk?P{1120,353}:P{526,353});
    P elbow={max(near.x+5,back.x+47),near.y+33};
    if(walk)elbow={near.x+16-22*cos(phase),near.y+107};
    if(death)elbow={near.x+47,min(674.,(near.y+back.y)*.5+35)};
    if(act=="attack01"){
        elbow.x=key(t,{484,561,614,568,408,364,361,391,484});
        elbow.y=key(t,{431,421,394,374,443,447,442,461,431});
    }
    arm(c,r,near,elbow,{back.x+37,back.y+37});
    if(!walk&&!death)paint(c,r.mantle,torso);
    if(!walk && layer!=Body)bow(c,r,weapon,draw,loaded);
    paint(c,r.fingers,at(back,{340,326},walk?-30:(release.x>0?0:angle)));
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
int main(int argc,char**argv){@autoreleasepool{
    Rig rig;
    NSString* output=[NSString stringWithUTF8String:argv[1]];
    // Same 1:1 shaft and fletching as the nocked sprite. Tip at (3, 26).
    auto arrow=CGImageCreateWithImageInRect(rig.arrow,CGRectMake(20,300,301,52));
    save(arrow,[output stringByAppendingString:@"/arrow.png"]);
    CGImageRelease(arrow);
    // The bow arm rotates around the nock in the game. Keep full poses for previews.
    for(Layer layer:{Body,BowArm}){
        auto atlas=context(3*1024,3*832);
        for(int i=0;i<9;i++){
            auto im=render(rig,"attack01",i,9,layer);
            paint(atlas,im,move(i%3*1024+512-X,i/3*832+732-Y));
            CGImageRelease(im);
        }
        auto img=CGBitmapContextCreateImage(atlas);
        save(img,[output stringByAppendingString:layer==Body?@"/shoot.png":@"/bow_arm.png"]);
        CGImageRelease(img);CGContextRelease(atlas);
    }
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
            paint(review,images[i*(count-1)/4],at({320.*i+175,240.*row+218},{X,Y},0,.295,.295));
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
