#include "../sprite_canvas.h"

// All joints are in the concept's pixel coordinates, soles at y=1242.
constexpr int X=710,Y=890,W=1420,H=1240;
T at(P dst,P src,double angle=0,double sx=1,double sy=1){
    return join(move(dst.x,dst.y),join(pivot({0,0},angle),
        join(CGAffineTransformMakeScale(sx,sy),move(-src.x,-src.y))));
}
Image cut(Image sheet,initializer_list<P> outline,bool shade=false){
    auto c=context(1219,1290);
    CGContextAddLines(c,outline.begin(),outline.size());
    CGContextClosePath(c);CGContextClip(c);paint(c,sheet);
    if(shade){
        CGContextSetBlendMode(c,kCGBlendModeSourceAtop);
        CGContextSetRGBFillColor(c,.08,.04,.12,.32);
        CGContextFillRect(c,CGRectMake(0,0,1219,1290));
    }
    auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);return im;
}
struct Rig {
    Image art=readPNG(@"../../../docs/chaos/concepts/peasant.png");
    Image base=readPNG(@"body.png");
    Image head=cut(art,{{393,30},{1060,30},{1060,370},{783,374},{787,425},{741,449},{688,415},{593,412},{587,361},{373,341}});
    Image tunic=cut(base,{{477,411},{600,398},{785,375},{959,358},{985,823},{864,861},{822,835},{780,860},{739,880},{726,877},{714,906},{704,878},{662,904},{651,1004},{605,950},{580,925},{546,906},{491,876},{484,851},{403,893},{389,426}});
    Image fork=cut(art,{{0,81},{324,73},{367,375},{394,404},{491,485},{809,712},{909,781},{1029,856},{1029,914},{962,914},{864,831},{774,759},{424,503},{350,432},{226,409},{0,416}});
    Image fist=cut(art,{{321,426},{367,379},{397,367},{457,412},{459,461},{418,500},{389,513},{352,483}});
    Image grip=cut(art,{{766,765},{808,696},{859,685},{911,722},{917,767},{883,818},{850,819}});
    Image sleeve=cut(art,{{838,431},{917,452},{1068,530},{1070,687},{994,675},{1004,610},{971,590},{932,602},{900,652},{830,611}});
    Image arm=cut(art,{{861,704},{901,650},{915,616},{961,591},{1000,595},{1008,630},{979,678},{910,746},{877,746}});
    Image pants=cut(art,{{678,897},{760,872},{819,839},{857,862},{938,959},{944,1048},{798,1071},{746,1046},{740,995}});
    Image plain=cut(art,{{383,910},{450,869},{487,859},{580,925},{508,1070},{320,1051}});
    Image cap=cut(base,{{470,491},{510,436},{549,427},{578,442},{602,474},{612,525},{577,567},{519,574},{491,551}});
    Image profile=readPNG(@"profile.png");
    Image sideBody=cut(profile,{{263,25},{957,25},{956,878},{743,878},{721,868},{673,896},{636,913},{618,889},{599,966},{581,894},{560,880},{548,906},{523,858},{516,830},{497,852},{477,845},{414,866},{267,868}});
    Image sideBoot[2],shaft[2],boot[2];
    Image thigh=cut(profile,{{423,870},{480,847},{518,851},{548,907},{503,1011},{496,1053},{348,1037},{367,946}});
    Image calf=cut(profile,{{609,931},{697,899},{776,940},{841,960},{835,1008},{753,1079},{672,1035}});

    Rig(){
        for(int i=0;i<2;i++){
            sideBoot[i]=cut(profile,{{305,1155},{345,1139},{411,1138},{425,1263},{193,1263},{181,1160}},!i);
            shaft[i]=cut(profile,{{304,1038},{373,1036},{477,1060},{437,1136},{400,1184},{323,1173},{300,1147}},!i);
        }
        for(int i=0;i<2;i++)boot[i]=cut(art,{{318,1056},{361,1025},{483,1044},{492,1080},{479,1258},{255,1258}},!i);
    }
};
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
Image render(Rig&r,string act,int n,int count){
    auto c=context(W,H);
    CGContextTranslateCTM(c,X-325,Y-621);
    CGContextScaleCTM(c,.5,.5);
    CGContextSetLineCap(c,kCGLineCapRound);
    double t=n/double(count-1),phase=n*2*M_PI/count;
    bool walk=act=="walk",death=act=="death";
    double dx=0,dy=0,lean=0,nod=0,turn=1,angle=0;
    P hand={393,442};
    if(walk){
        dy=key(fmod(phase/M_PI,1.),{8,21,17,5,-4,-7,-4,2,8});
        lean=-6+1.6*sin(2*phase-.6);
        hand={274+42*cos(phase-.22),515+dy+9*sin(phase)};
        angle=-13+2.6*cos(phase-.4);
    }else if(act=="idle"){
        dy=-9*(1-cos(phase));nod=1.6*sin(phase);
        hand.y+=dy;
    }else if(act=="attack01"){
        dx=key(t,{0,38,77,52,-108,-135,-83,-24,0});
        dy=key(t,{0,16,43,70,72,80,54,23,0});
        lean=key(t,{0,4,8,-2,-18,-21,-14,-6,0});
        nod=-lean*.65;
        hand.x=key(t,{393,471,510,340,19,3,155,336,393});
        hand.y=key(t,{442,475,577,630,686,705,624,526,442});
        angle=key(t,{0,-11,-30,-38,-39,-39,-31,-14,0});
        turn=key(t,{1,1,.97,.86,.75,.75,.8,.93,1});
    }else if(act=="block"){
        double k=key(t,{0,.48,1,.96,.89,.95,.8,.37,0});
        dx=36*k;dy=73*k;lean=6*k;nod=-11*k;
        hand={422-29*(1-k),442-140*k};angle=30*k;
    }else if(act=="hurt"){
        double k=key(t,{0,1,.73,.31,.06,0});
        dx=85*k;dy=31*k;lean=13*k;nod=10*k;
        hand={393+97*k,442+101*k};angle=-18*k;
    }else if(death){
        dx=key(t,{0,64,33,-16,-67,-96,-125,-135,-135});
        dy=key(t,{0,-16,75,182,239,210,182,149,144});
        lean=key(t,{0,11,-4,-16,-21,-36,-59,-81,-79});
        nod=key(t,{0,7,-9,-18,-24,-23,-19,-25,-25});
        hand.x=key(t,{393,458,362,288,216,151,117,127,129});
        hand.y=key(t,{442,491,659,798,946,1080,1170,1153,1172});
        angle=key(t,{0,-7,-17,-25,-30,-34,-36,-35,-36});
    }
    T torso=at({650+dx,765+dy},{650,765},lean,turn,1);
    for(int i=0;i<2;i++){
        double x=i?902:398,y=1242,roll=0,side=i?-1:1;
        if(walk){
            // Eight 55 px increments match 220 atlas pixels of ground travel.
            int step=(n+8*i)%16;
            double u=max(0,step-8)/8.;
            x=650+(step<=8?-220+55.*step:key(u,{220,233,193,113,8,-97,-179,-221,-220}));
            y-=key(u,{0,12,39,66,73,60,37,14,0});
            roll=step<=8?key(step/8.,{9,0,0,0,0,0,0,-3,-12}):key(u,{-12,-19,-22,-17,-8,0,6,10,9});
            T shoe=join(move(x,y),join(pivot({roll>0?48.:-141.,0},roll),move(-358,-1242)));
            P hip={650+(i?1:-1)*36*cos(phase),804+dy};
            // The planted sole pivots independently at the ankle. Keep the cuff
            // on the shin axis even when the trailing leg is fully extended.
            P ankle=pt(shoe,{376,1159});
            double reach=hypot(ankle.x-hip.x,ankle.y-hip.y);
            double bend=key(step/16.,{19,39,55,50,37,25,17,14,25,53,84,108,113,99,68,33,19});
            P knee=hinge(hip,ankle,hypot(reach*.5,bend),1);
            double f=90./hypot(knee.x-ankle.x,knee.y-ankle.y);
            P cuff={ankle.x+f*(knee.x-ankle.x),ankle.y+f*(knee.y-ankle.y)};
            assert((ankle.y-hip.y)*(knee.x-hip.x)<(ankle.x-hip.x)*(knee.y-hip.y));
            paint(c,r.shaft[i],segment(cuff,ankle,{399,1067},{376,1159}));
            paint(c,r.sideBoot[i],shoe);
            trouser(c,r.calf,knee,cuff,{676,965},{779,1021},69);
            if(i)trouser(c,r.thigh,hip,knee,{504,866},{426,977},76);
            else trouser(c,r.plain,hip,knee,{497,890},{438,983},74);
            continue;
        }else if(death){
            double k=clamp((t-.18)*3,0.,1.);
            x+=(i?189:437)*k;y-=12*k;roll=-80*k;side=1;
        }
        T foot=join(move(x,y),join(pivot({roll>0?53.:-92.,0},roll),at({0,0},{398,1242},0,side,1)));
        P hip=pt(torso,{650.+(i?108:-108),815});
        P ankle=pt(foot,{425,1063});
        P knee=hinge(hip,ankle,143,1);
        if(!death)knee.x=(knee.x+ankle.x)*.5;
        if(death && t>=.25)knee={ankle.x-159,min(1151.,ankle.y+55)};
        paint(c,r.boot[i],foot);
        // Separate thigh and calf with an overlapping fold at the bent knee.
        Image cloth=i?r.pants:r.plain;
        P top=i?P{769,897}:P{502,901},bottom=i?P{842,1050}:P{422,1046};
        auto leg=[&](P a,P b){
            paint(c,cloth,segment(a,b,top,bottom,.92));
        };
        if(!death){leg(hip,ankle);continue;}
        paint(c,r.plain,segment({knee.x+.35*(knee.x-ankle.x),knee.y+.35*(knee.y-ankle.y)},ankle,{502,901},{422,1046},i?-.92:.92));
        leg(hip,{knee.x+.25*(knee.x-hip.x),knee.y+.25*(knee.y-hip.y)});
    }
    T tool=at(hand,{393,442},angle);
    auto drawArm=[&](bool near){
        P shoulder=pt(torso,near?P{843,503}:P{535,486});
        if(walk)shoulder=pt(torso,{near?702-46*cos(phase):575+46*cos(phase),503});
        P wrist=near?pt(tool,{869,731}):pt(tool,{390,478});
        P elbow={shoulder.x+107+(wrist.x-shoulder.x)*.38,shoulder.y+117+(wrist.y-shoulder.y-228)*.37};
        if(!near){
            elbow={wrist.x+(shoulder.x-wrist.x)*.36,(shoulder.y+wrist.y)*.5+96};
            if(death)elbow.y=min(1110.,elbow.y);
        }
        if(near&&act=="attack01"){
            // Keep the outside elbow behind the wrists through the thrust.
            elbow={key(t,{960,1056,1090,999,749,707,809,920,960}),
                   key(t,{620,558,470,510,600,600,554,571,620})};
        }
        paint(c,r.cap,at(shoulder,{543,502},lean,near?1.13:-1.13,1.12));
        paint(c,r.sleeve,segment(shoulder,elbow,{851,503},{955,606},near?1:-1));
        line(c,elbow,wrist,66,0x923f2c);
        paint(c,r.arm,segment(elbow,wrist,{959,617},{881,720}));
    };
    drawArm(false);
    if(walk)paint(c,r.sideBody,join(torso,move(63,0)));
    else paint(c,r.tunic,torso);
    drawArm(true);
    if(!walk)paint(c,r.head,join(torso,pivot({742,404},nod)));
    paint(c,r.fork,tool);paint(c,r.fist,tool);paint(c,r.grip,tool);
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
