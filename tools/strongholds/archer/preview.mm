#include "../sprite_canvas.h"
int main(int argc,char**argv){@autoreleasepool{
    NSString* dir=[NSString stringWithUTF8String:argv[1]];
    auto url=[NSURL fileURLWithPath:@"../../../docs/chaos/archer.gif"];
    vector<pair<string,int>> clip={{"idle",9},{"walk",32},{"idle",4},{"attack01",9},{"idle",4},{"block",9},{"attack01",9},{"hurt",6},{"death",9}};
    int count=0;for(auto [name,n]:clip)count+=n;
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),count,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    int x=1250;
    for(auto [act,n]:clip)for(int i=0;i<n;i++){@autoreleasepool{
        auto im=readPNG([dir stringByAppendingFormat:@"/%s%d.png",act.c_str(),i%16]);
        auto c=context(960,520);
        CGContextSetRGBFillColor(c,.166,.080,.208,1);
        CGContextFillRect(c,CGRectMake(0,0,960,520));
        if(act=="walk")x=1250-round(i*27.5);else if(x<450)x=370;
        // Follow the march partway to leave room for the bow.
        double center=422+(x-370)*.37;
        CGContextSetRGBFillColor(c,.06,.02,.08,.8);
        CGContextFillEllipseInRect(c,CGRectMake(center-118,430,236,16));
        CGContextSetInterpolationQuality(c,kCGInterpolationHigh);
        paint(c,im,join(move(center,438),join(CGAffineTransformMakeScale(.54,.54),move(-710,-890))));
        double delay=act=="walk"?.05:act=="idle"?.16:act=="death"?(i==8?.85:.125):act=="attack01"?1./(1.7*9):.1;
        auto frame=CGBitmapContextCreateImage(c);
        CGImageDestinationAddImage(gif,frame,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@(delay)}});
        CGImageRelease(frame);CGImageRelease(im);CGContextRelease(c);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
