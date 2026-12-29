#include "../sprite_canvas.h"
#import <CoreText/CoreText.h>

// A short contact sheet using the same frames as the review page.
int main(){@autoreleasepool{
    NSString* dir=@"../../../docs/chaos/review/fights";
    int codes[]={6,8,10,12,13,14};
    NSArray *labels=@[@"06    Удар Инквизитора",@"08    Лёд против Гончей",@"10    Два щита",@"12    Кулаки против секиры",@"13    Призыв мёртвых",@"14    Секира против меча"];
    Image tiles[6];
    for(int k=0;k<6;k++){
        NSURL* url=[NSURL fileURLWithPath:[dir stringByAppendingFormat:@"/%02d-small.jpg",codes[k]]];
        auto src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
        tiles[k]=CGImageSourceCreateImageAtIndex(src,0,nullptr);CFRelease(src);
    }
    auto url=[NSURL fileURLWithPath:[dir stringByAppendingString:@"/preview.gif"]];
    auto gif=CGImageDestinationCreateWithURL((__bridge CFURLRef)url,CFSTR("com.compuserve.gif"),90,nullptr);
    CGImageDestinationSetProperties(gif,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"LoopCount":@0}});
    auto font=CTFontCreateWithName(CFSTR("HelveticaNeue-Medium"),14,nullptr);
    auto fg=CGColorCreateGenericRGB(.94,.82,.63,1);
    for(int i=0;i<90;i++){@autoreleasepool{
        auto c=context(996,404);
        CGContextSetRGBFillColor(c,.1,.07,.12,1);CGContextFillRect(c,CGRectMake(0,0,996,404));
        for(int k=0;k<6;k++){
            double x=4+k%3*332,y=4+k/3*202;
            auto cell=CGImageCreateWithImageInRect(tiles[k],CGRectMake(i%9*324,i/9*162,324,162));
            paint(c,cell,move(x,y));CGImageRelease(cell);
            auto text=[[NSAttributedString alloc]initWithString:labels[k] attributes:@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font,(__bridge NSString*)kCTForegroundColorAttributeName:(__bridge id)fg}];
            auto l=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)text);
            CGContextSaveGState(c);CGContextSetShouldAntialias(c,true);
            CGContextTranslateCTM(c,x+8,y+184);CGContextScaleCTM(c,1,-1);CGContextSetTextPosition(c,0,0);
            CTLineDraw(l,c);CGContextRestoreGState(c);CFRelease(l);
        }
        auto im=CGBitmapContextCreateImage(c);CGContextRelease(c);
        CGImageDestinationAddImage(gif,im,(__bridge CFDictionaryRef)@{@"{GIF}":@{@"DelayTime":@(i%3==0?.06:.07)}});
        CGImageRelease(im);
    }}
    assert(CGImageDestinationFinalize(gif));CFRelease(gif);
}}
