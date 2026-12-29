#include "../sprite_canvas.h"
int main(int argc,char**argv){@autoreleasepool{
    if(argc!=3)return 1;
    int count=string(argv[2])=="horde"?160:(string(argv[2])=="horde_levels"||string(argv[2])=="horde_heal")?60:125;
    auto url=[NSURL fileURLWithPath:[NSString stringWithFormat:@"../../../docs/chaos/%s.gif",argv[2]]];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),count,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    for(int i=0;i<count;i++){@autoreleasepool{
        auto im=readPNG([NSString stringWithFormat:@"%s/%d.png",argv[1],i]);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@0.05}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
