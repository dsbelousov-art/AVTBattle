#include "../sprite_canvas.h"
#import <CoreText/CoreText.h>
#include <map>
#include <fstream>
struct Role{string folder;const char* title;};
Role roster[]={
    {"dawn_peasant","Крестьянин"},{"dawn_archer","Стрелок дозора"},{"dawn_militia","Ополченец"},{"dawn_hound","Гончая"},{"dawn_priest","Жрец Рассвета"},
    {"dawn_captain","Капитан стражи"},{"dawn_berserker","Барон · Воевода"},{"dawn_inquisitor","Инквизитор"},{"raised_guard","Скелет-воин"},{"raised_bow","Скелет-лучник"},
    {"horde_warrior","Орк-воин"},{"horde_bow","Орк-лучник"},{"horde_iron","Бронированный орк"},{"horde_rider","Наездник"},{"horde_shaman","Шаман"},
    {"horde_fire","Огненный шаман"},{"horde_ice","Ледяной шаман"},{"abyss_demon","Демон"},{"wraith","Призрак-некромант"}};
constexpr int w=416,h=280,cols=8,base=248;
NSString* out=@"../../../docs/chaos/review";
void bg(Canvas c,int width,int height){
    CGContextSetRGBFillColor(c,33./255,22./255,38./255,1);CGContextFillRect(c,CGRectMake(0,0,width,height));
    CGContextSetInterpolationQuality(c,kCGInterpolationHigh);
}
void stamp(Canvas c,Image im,int frame,int nx,int ny,P pos,double scale){
    int width=CGImageGetWidth(im)/nx,height=CGImageGetHeight(im)/ny;
    Image cell=CGImageCreateWithImageInRect(im,CGRectMake((frame%nx)*width,(frame/nx)*height,width,height));
    paint(c,cell,join(move(pos.x,pos.y),join(CGAffineTransformMakeScale(scale,abs(scale)),move(-width/2.,100-height))));
    CGImageRelease(cell);
}
void title(Canvas c,NSString* text,double x,double y){
    auto font=CTFontCreateWithName(CFSTR("HelveticaNeue-Medium"),15,nullptr);
    auto fg=CGColorCreateGenericRGB(.94,.82,.63,1);
    auto s=[[NSAttributedString alloc]initWithString:text attributes:@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font,(__bridge NSString*)kCTForegroundColorAttributeName:(__bridge id)fg}];
    auto l=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)s);
    CGContextSaveGState(c);CGContextSetShouldAntialias(c,true);CGContextTranslateCTM(c,x-CTLineGetTypographicBounds(l,nullptr,nullptr,nullptr)/2,y);CGContextScaleCTM(c,1,-1);
    CGContextSetTextMatrix(c,CGAffineTransformIdentity);CGContextSetTextPosition(c,0,0);CTLineDraw(l,c);
    CGContextRestoreGState(c);CFRelease(l);CGColorRelease(fg);CFRelease(font);
}
void jpeg(Image im,NSString* file){
    auto dest=CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:file],CFSTR("public.jpeg"),1,nullptr);
    CGImageDestinationAddImage(dest,im,(__bridge CFDictionaryRef)@{(__bridge NSString*)kCGImageDestinationLossyCompressionQuality:@.94});
    assert(CGImageDestinationFinalize(dest));CFRelease(dest);
}
int main(){@autoreleasepool{
    [[NSFileManager defaultManager]createDirectoryAtPath:out withIntermediateDirectories:YES attributes:nil error:nil];
    ofstream data("../../../docs/chaos/review/roster.js");
    data<<"const roster=[\n";
    constexpr int N=sizeof(roster)/sizeof(Role),tw=244,th=192;
    vector<map<string,int>> clips(N);
    vector<Image> thumbnails[N];
    for(int i=0;i<N;i++){@autoreleasepool{
        auto role=roster[i];string folder=role.folder;
        NSString* dir=[NSString stringWithFormat:@"../../../assets/tiny_rpg/%s/",folder.c_str()];
        auto sheet=context(w*cols,h*11);bg(sheet,w*cols,h*11);
        int start=0;
        data<<"{name:'"<<role.title<<"',id:'"<<folder<<"',clips:{";
        for(string act:{"idle","walk","attack01","block","hurt","aoe","enrage","summon","heal","rise","death"}){@autoreleasepool{
            if(folder=="wraith"&&act=="attack01")continue;
            auto path=[dir stringByAppendingFormat:@"%s.png",act.c_str()];
            if(![[NSFileManager defaultManager] fileExistsAtPath:path])continue;
            clips[i][act]=start;
            int nx=act=="walk"?4:3,ny=act=="hurt"?2:folder=="dawn_hound"&&act=="walk"?8:nx;
            auto im=readPNG(path);
            auto layer=[dir stringByAppendingString:@"bow_arm.png"];
            auto arm=act=="attack01"&&[[NSFileManager defaultManager] fileExistsAtPath:layer]?readPNG(layer):nullptr;
            double scale=.222*(folder.find("raised_")==0?.88:folder=="dawn_hound"?.9:1)*(i>=8?-1:1);
            data<<act<<":["<<start<<","<<nx*ny<<"],";
            for(int j=0;j<nx*ny;j++,start++){
                assert(start<88);
                int x=w*(start%cols),y=h*(start/cols);
                P pos={x+w*.5,double(y+base)};
                CGContextSaveGState(sheet);CGContextClipToRect(sheet,CGRectMake(x,y,w,h));
                CGContextSetRGBFillColor(sheet,0,0,0,.37);
                double radius=(i==3||i==13||i==17)?71:43;
                CGContextFillEllipseInRect(sheet,CGRectMake(pos.x-radius,pos.y-5,2*radius,11));
                if(arm)stamp(sheet,arm,j,nx,ny,pos,scale);
                stamp(sheet,im,j,nx,ny,pos,scale);
                CGContextRestoreGState(sheet);
            }
            CGImageRelease(im);if(arm)CGImageRelease(arm);
        }}
        data<<"}},\n";assert(start>0);
        auto im=CGBitmapContextCreateImage(sheet);CGContextRelease(sheet);
        jpeg(im,[out stringByAppendingFormat:@"/%s.jpg",folder.c_str()]);
        for(int j=0;j<start;j++){
            auto cell=CGImageCreateWithImageInRect(im,CGRectMake(j%cols*w,j/cols*h,w,h));
            auto tile=context(tw,th);bg(tile,tw,th);
            paint(tile,cell,join(move(tw*.5,156),join(CGAffineTransformMakeScale(.624,.624),move(-w*.5,-base))));
            title(tile,[NSString stringWithFormat:@"%02d   %@",i+1,[NSString stringWithUTF8String:role.title]],tw*.5,182);
            thumbnails[i].push_back(CGBitmapContextCreateImage(tile));
            CGContextRelease(tile);CGImageRelease(cell);
        }
        CGImageRelease(im);
        printf("%s %d\n",folder.c_str(),start);fflush(stdout);
    }}
    data<<"];\n";data.close();
    constexpr int frames=9+16+9+9+6+9;
    auto url=[NSURL fileURLWithPath:[out stringByAppendingString:@"/army.gif"]];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),frames,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    for(int j=0;j<frames;j++){@autoreleasepool{
        auto c=context(tw*5,th*4);bg(c,tw*5,th*4);
        for(int i=0;i<N;i++){
            auto &a=clips[i];
            string special=a.count("aoe")?"aoe":a.count("summon")?"summon":a.count("heal")?"heal":a.count("block")?"block":"attack01";
            int f=j<9?(a.count("rise")?a["rise"]+j:j):j<25?a["walk"]+(j-9)*(i==3?2:1):j<34?a[i==18?"summon":"attack01"]+j-25:j<43?a[special]+j-34:j<49?a["hurt"]+j-43:a["death"]+j-49;
            paint(c,thumbnails[i][f],move(tw*(i%5),th*(i/5)));
        }
        title(c,@"ДАЛЬНИЕ РУБЕЖИ",tw*4.5,th*3+83);
        title(c,j<9?@"Ожидание":j<25?@"Движение":j<34?@"Атака":j<43?@"Боевые действия":j<49?@"Ранение":@"Гибель",tw*4.5,th*3+111);
        auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);
        if(j==0)save(im,[out stringByAppendingString:@"/index.png"]);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@(j==frames-1?.47:j<9?.13:.09)}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
