#version 330 compatibility
// Pass 1 (v4.2): screen-space point-light extraction, stage 2 - clustering.
// The first MAX_POINT_LIGHTS texels of row 0 in colortex14 receive the final light list.
// Each of those texels reads all tile results from colortex9 and clusters them greedily
// (tiles closer than 1.25 blocks belong to the same light, centre = pixel-weighted mean).
// Every texel runs the same deterministic clustering, ranks the clusters by
// size / distance to the camera and outputs the cluster whose rank equals its index.
// Output: colortex14 texel (i,0) = (view-space centre xyz, weight), weight 0 = unused.
#include "/lib/settings.glsl"

uniform sampler2D colortex9;
uniform float viewWidth;
uniform float viewHeight;

in vec2 uv;

/* RENDERTARGETS: 14 */
layout(location=0) out vec4 outLight;

#define LIGHT_TILE 32
#define MAX_CLUSTERS 16

void main(){
    ivec2 px=ivec2(gl_FragCoord.xy);
    outLight=vec4(0.0);
    if(px.y!=0||px.x>=MAX_POINT_LIGHTS) return;

    ivec2 res=ivec2(viewWidth,viewHeight);
    ivec2 nT=(res+LIGHT_TILE-1)/LIGHT_TILE;
    vec4 cl[MAX_CLUSTERS];
    for(int j=0;j<MAX_CLUSTERS;j++) cl[j]=vec4(0.0);
    int n=0;
    for(int ty=0;ty<160;ty++){
        if(ty>=nT.y) break;
        for(int tx=0;tx<256;tx++){
            if(tx>=nT.x) break;
            vec4 t=texelFetch(colortex9,ivec2(tx,ty),0);
            if(t.w<=0.0) continue;
            bool merged=false;
            for(int j=0;j<MAX_CLUSTERS;j++){
                if(j>=n) break;
                vec3 c=cl[j].xyz/cl[j].w;
                if(distance(c,t.xyz)<1.25){
                    cl[j]+=vec4(t.xyz*t.w,t.w);
                    merged=true;
                    break;
                }
            }
            if(!merged&&n<MAX_CLUSTERS){
                cl[n]=vec4(t.xyz*t.w,t.w);
                n++;
            }
        }
    }
    // rank: large (many pixels) and close lights first
    float score[MAX_CLUSTERS];
    for(int j=0;j<MAX_CLUSTERS;j++){
        if(j>=n){score[j]=-1.0;continue;}
        vec3 c=cl[j].xyz/cl[j].w;
        score[j]=min(cl[j].w,24.0)/(1.0+dot(c,c)*0.02);
    }
    for(int j=0;j<MAX_CLUSTERS;j++){
        if(j>=n) break;
        int rank=0;
        for(int k=0;k<MAX_CLUSTERS;k++){
            if(k>=n) break;
            if(score[k]>score[j]||(score[k]==score[j]&&k<j)) rank++;
        }
        if(rank==px.x){
            outLight=vec4(cl[j].xyz/cl[j].w,cl[j].w);
            return;
        }
    }
}
