#version 330 compatibility
// Pass 0 (v4.2): screen-space point-light extraction, stage 1 - tiles.
// The screen is split into 32 x 32 px tiles. One output texel per tile (bottom-left corner of
// colortex9) samples its tile every 4 px and looks for pixels whose material ID (colortex1.b)
// marks a light-source block (torch, lantern, glowstone, sea lantern, shroomlight, lava ...).
// Pixels within 1 block of the first hit are averaged -> view-space position of that light part.
// Output: colortex9 = (view-space xyz, number of light pixels), 0 = no light in the tile.
// v4.4: the TOP row of colortex9 also receives a copy of last frame's light cache (colortex14 row 1).
// composite1 reads the history from here and writes the new cache to colortex14, so no buffer is
// ever read and written in the same pass (in v4.3 the cache was read and written in one pass,
// which does not reliably persist between frames -> remembered lights were lost).
#include "/lib/settings.glsl"
#include "/lib/encode.glsl"

uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex14;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjectionInverse;
uniform float viewWidth;
uniform float viewHeight;

in vec2 uv;

/* RENDERTARGETS: 9 */
layout(location=0) out vec4 outTile;

#define LIGHT_TILE 32
#define MAT_LAVA 7
#define MAT_LIGHTSRC 12

vec3 viewPosAtPx(ivec2 sp,float depth){
    vec2 t=(vec2(sp)+0.5)/vec2(viewWidth,viewHeight);
    vec4 v=gbufferProjectionInverse*vec4(vec3(t,depth)*2.0-1.0,1.0);
    return v.xyz/v.w;
}

void main(){
    ivec2 px=ivec2(gl_FragCoord.xy);
    ivec2 res=ivec2(viewWidth,viewHeight);
    ivec2 nT=(res+LIGHT_TILE-1)/LIGHT_TILE;
    outTile=vec4(0.0);
    if(px.y==res.y-1){
        if(px.x<32) outTile=texelFetch(colortex14,ivec2(px.x,1),0);   // history copy
        return;
    }
    if(px.x>=nT.x||px.y>=nT.y) return;

    vec3 anchor=vec3(0.0);
    bool hasAnchor=false;
    vec3 sum=vec3(0.0);
    float cnt=0.0;
    for(int y=0;y<8;y++){
        for(int x=0;x<8;x++){
            ivec2 sp=px*LIGHT_TILE+ivec2(x,y)*4+2;
            if(sp.x>=res.x||sp.y>=res.y) continue;
            vec4 lm=texelFetch(colortex1,sp,0);
            int mat=int(lm.b*255.0+0.5);
            // v4.6: only point / small lights (10050). Lava is an AREA light: its representative point
            // jumped between blocks while moving and cast long false shadow bands -> excluded.
            if(mat!=MAT_LIGHTSRC) continue;
            float d=texelFetch(depthtex1,sp,0).r;
            if(d>=1.0) continue;
            vec3 p=viewPosAtPx(sp,d);
            // surface pixel -> a point inside the light block (so the centre snap in composite1
            // always lands in the right block, also for full blocks like glowstone)
            p-=gbGeoNormal(texelFetch(colortex2,sp,0))*0.30;
            if(!hasAnchor){anchor=p;hasAnchor=true;}
            if(distance(p,anchor)>1.0) continue;              // another light in the same tile: ignore
            sum+=p;
            cnt+=1.0;
        }
    }
    if(cnt>0.0) outTile=vec4(sum/cnt,cnt);
}
