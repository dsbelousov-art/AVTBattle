#include "../sprite_canvas.h"
// Encode the 120 captures produced by duel.gd at --fixed-fps 20.
int main(int argc,char**argv){@autoreleasepool{
    if(argc!=2)return 1;
    auto url=[NSURL fileURLWithPath:@"../../../docs/chaos/militia_commander.gif"];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),120,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    for(int i=0;i<120;i++){@autoreleasepool{
        auto im=readPNG([NSString stringWithFormat:@"%s/%d.png",argv[1],i]);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@0.05}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
