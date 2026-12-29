#pragma once
#include "sprite_canvas.h"

// Shared militia/captain swing in militia concept coordinates.
struct SwordCut {
    double dx,dy,lean,angle;
    P hand,elbow;
    explicit SwordCut(double t):
        dx(key(t,{0,12,23,9,-30,-41,-26,-8,0})),
        dy(key(t,{0,7,-4,-9,9,15,12,4,0})),
        lean(key(t,{0,6,10,-3,-14,-12,-6,-2,0})),
        angle(key(t,{-26,-2,14,-27,-64,-96,-99,-64,-26})),
        hand{key(t,{145,151,143,134,77,39,66,114,145}),key(t,{460,405,342,334,383,452,489,488,460})},
        elbow{key(t,{208,223,218,206,153,158,174,207,208}),key(t,{470,478,456,424,438,476,493,494,470})} {}
};
