#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include <vector>
#include <cmath>
#include <algorithm>
#include <string>
using namespace std;
using P=CGPoint;
using T=CGAffineTransform;
using Image=CGImageRef;
using Canvas=CGContextRef;
constexpr double halfTurn=M_PI;
T identity=CGAffineTransformIdentity;
T move(double x,double y){return CGAffineTransformMakeTranslation(x,y);}
T join(T a,T b){return CGAffineTransformConcat(b,a);}
T pivot(P p,double a){return join(join(move(p.x,p.y),CGAffineTransformMakeRotation(a*halfTurn/180)),move(-p.x,-p.y));}
P pt(T t,P p){return CGPointApplyAffineTransform(p,t);}
// Solve a two-link chain from the end points. Positive side bends to
// the right of a downward vector in screen coordinates.
inline P bendJoint(P start,P end,double length,double side){
    double dx=end.x-start.x,dy=end.y-start.y,d=max(0.001,hypot(dx,dy));
    double offset=side*sqrt(max(0.,length*length-d*d*.25))/d;
    return {(start.x+end.x)*.5+dy*offset,(start.y+end.y)*.5-dx*offset};
}
Canvas context(int w,int h){
    auto cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    Canvas c=CGBitmapContextCreate(nullptr,w,h,8,w*4,cs,kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(cs);
    CGContextTranslateCTM(c,0,h); CGContextScaleCTM(c,1,-1);
    CGContextSetInterpolationQuality(c,kCGInterpolationNone);
    CGContextSetShouldAntialias(c,false);
    return c;
}
Image readPNG(NSString* name){
    auto src=CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:name],nullptr);
    assert(src); auto im=CGImageSourceCreateImageAtIndex(src,0,nullptr); CFRelease(src);return im;
}
void save(Image i,NSString* path){
    auto d=CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path],CFSTR("public.png"),1,nullptr);
    CGImageDestinationAddImage(d,i,nullptr);assert(CGImageDestinationFinalize(d));CFRelease(d);
}
void paint(Canvas c,Image im,T t=identity){
    CGContextSaveGState(c); CGContextConcatCTM(c,t);
    int h=CGImageGetHeight(im);
    CGContextTranslateCTM(c,0,h);CGContextScaleCTM(c,1,-1);
    CGContextDrawImage(c,CGRectMake(0,0,CGImageGetWidth(im),h),im);CGContextRestoreGState(c);
}
void color(Canvas c,int hex,double alpha=1){
    CGContextSetRGBStrokeColor(c,((hex>>16)&255)/255.,((hex>>8)&255)/255.,(hex&255)/255.,alpha);
}
void line(Canvas c,P p,P q,double w,int hex,double alpha=1){
    color(c,hex,alpha); CGContextSetLineWidth(c,w);CGContextMoveToPoint(c,p.x,p.y);CGContextAddLineToPoint(c,q.x,q.y);CGContextStrokePath(c);
}
double key(double t,initializer_list<double> keys){
    double p=clamp(t,0.,1.)*(keys.size()-1);
    int i=min(int(keys.size()-2),int(p));
    return keys.begin()[i]+(p-i)*(keys.begin()[i+1]-keys.begin()[i]);
}
