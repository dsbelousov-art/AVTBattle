#include "../sprite_canvas.h"
// Encode the 125 captures produced by duel.gd at --fixed-fps 20.
int main(int argc,char**argv){@autoreleasepool{
    if(argc!=3)return 1;
    bool retreat=string(argv[2])=="retreat";
    bool rate=string(argv[2])=="cadence";
    bool levels=string(argv[2])=="levels";
    int count=levels?60:rate?80:retreat?100:125;
    auto url=[NSURL fileURLWithPath:levels?@"../../../docs/chaos/archer_levels.gif":rate?@"../../../docs/chaos/archer_cadence.gif":retreat?@"../../../docs/chaos/retreat.gif":@"../../../docs/chaos/archer_duel.gif"];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),count,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    for(int i=0;i<count;i++){@autoreleasepool{
        auto im=readPNG([NSString stringWithFormat:@"%s/%d.png",argv[1],i]);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@0.05}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
