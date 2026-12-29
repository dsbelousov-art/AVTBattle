#include "../sprite_canvas.h"
// Encode the 76 captures produced by duel.gd at --fixed-fps 20.
int main(int argc,char**argv){@autoreleasepool{
    if(argc!=2)return 1;
    auto url=[NSURL fileURLWithPath:@"../../../docs/chaos/peasant_duel.gif"];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),76,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    for(int i=0;i<76;i++){@autoreleasepool{
        auto im=readPNG([NSString stringWithFormat:@"%s/%d.png",argv[1],i]);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@0.05}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
