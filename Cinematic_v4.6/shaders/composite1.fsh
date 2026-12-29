#version 330 compatibility
// Pass 1 (v4.4): point-light clustering + Temporal Light Memory.
// v4.4: history is read from the top row of colortex9 (copied there by composite), the new cache
// is written to colortex14 row 1 - no buffer is read and written in the same pass any more.
// A light that is only partly on screen (clipped at the edge) keeps its remembered centre and
// its largest observed size, so the light list does not change when it crosses the screen edge.
// colortex14 is NOT cleared (history):
//   row 1, texels 0..LIGHT_CACHE_SIZE-1 : light cache. xyz = position relative to floor(cameraPosition)
//       (re-anchored every frame by the INTEGER camera block delta -> no drift), quantised to 1/16 block.
//       w = pixel weight of the light (>0 = valid).
//   row 0, texels 0..MAX_POINT_LIGHTS-1 : active light list for composite2, VIEW space (same format as v4.2).
// Every frame:
//   1. the lights visible now are clustered from the tiles of composite (unchanged v4.2 logic)
//   2. last frame's cache is re-anchored; entries that are on screen, not hidden behind something,
//      and have no light-source pixel around them any more are deleted (block broken / removed)
//   3. new list = visible lights + remembered lights that were not seen again (behind the camera,
//      off screen, hidden), limited to LIGHT_MEMORY_RANGE blocks
//   4. the closest / largest MAX_POINT_LIGHTS of that list go to row 0
#include "/lib/settings.glsl"

uniform sampler2D colortex1;
uniform sampler2D colortex9;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform float viewWidth;
uniform float viewHeight;

in vec2 uv;

/* RENDERTARGETS: 14 */
layout(location=0) out vec4 outLight;

#define LIGHT_TILE 32
#define MAX_CLUSTERS 16
#define MAX_LIST 48
#define MAT_LAVA 7
#define MAT_LIGHTSRC 12

// ---------- conversions ----------
vec3 viewToAnchor(vec3 v){
    return (gbufferModelViewInverse*vec4(v,1.0)).xyz+cameraPosition-floor(cameraPosition);
}
vec3 anchorToView(vec3 a){
    return (gbufferModelView*vec4(a+floor(cameraPosition)-cameraPosition,1.0)).xyz;
}
vec3 quantise(vec3 a){return floor(a*16.0+0.5)/16.0;}
// v4.6: lights are stored at the CENTRE of their block. Anchor space is relative to the integer
// floor(cameraPosition), so floor(a)+0.5 is exactly the world block centre: the position no
// longer depends on which pixels of the light happen to be visible -> no drifting or jumping.
vec3 blockCentre(vec3 a){return floor(a)+0.5;}

// ---------- 1. visible lights (v4.2 clustering, view space) ----------
int clusterVisible(out vec4 cl[MAX_CLUSTERS]){
    for(int j=0;j<MAX_CLUSTERS;j++) cl[j]=vec4(0.0);
    ivec2 res=ivec2(viewWidth,viewHeight);
    ivec2 nT=(res+LIGHT_TILE-1)/LIGHT_TILE;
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
    for(int j=0;j<MAX_CLUSTERS;j++){
        if(j>=n) break;
        cl[j]=vec4(cl[j].xyz/cl[j].w,cl[j].w);
    }
    return n;
}

// ---------- 2. is a remembered light still there? ----------
// Returns false only when its position is clearly visible on screen and no light-source pixel
// is found around it. Hidden or off-screen lights are kept.
bool stillThere(vec3 a){
    vec3 v=anchorToView(a);
    if(v.z>-0.3) return true;                                    // behind the camera
    vec4 c=gbufferProjection*vec4(v,1.0);
    vec3 s=c.xyz/c.w*0.5+0.5;
    if(any(lessThan(s.xy,vec2(0.02)))||any(greaterThan(s.xy,vec2(0.98)))) return true;   // off screen
    if(-v.z>48.0) return true;                                   // too small to judge
    float d=texture(depthtex1,s.xy).r;
    vec3 sceneV;
    {
        vec4 p=gbufferProjectionInverse*vec4(vec3(s.xy,d)*2.0-1.0,1.0);
        sceneV=p.xyz/p.w;
    }
    float diff=(-sceneV.z)-(-v.z);                               // <0: something in front of the light
    if(d<1.0&&diff<-0.9) return true;                            // hidden behind a wall: keep
    // look for light-source pixels around the projected position (radius ~0.7 block on screen)
    float rPx=clamp(0.7*gbufferProjection[1][1]*viewHeight*0.5/max(-v.z,0.5),3.0,40.0);
    vec2 pixel=1.0/vec2(viewWidth,viewHeight);
    for(int y=-2;y<=2;y++){
        for(int x=-2;x<=2;x++){
            vec2 st=s.xy+vec2(float(x),float(y))*0.5*rPx*pixel;
            if(any(lessThan(st,vec2(0.0)))||any(greaterThan(st,vec2(1.0)))) continue;
            int m=int(texture(colortex1,st).b*255.0+0.5);
            if(m==MAT_LIGHTSRC) return true;
        }
    }
    return false;                                                // visible spot, no light: removed
}

void main(){
    ivec2 px=ivec2(gl_FragCoord.xy);
    outLight=vec4(0.0);
    bool rowList=(px.y==0&&px.x<MAX_POINT_LIGHTS);
    bool rowCache=(px.y==1&&px.x<LIGHT_CACHE_SIZE);
    if(!rowList&&!rowCache) return;

    // 1. visible lights, converted to anchor space
    vec4 vis[MAX_CLUSTERS];
    int nVis=clusterVisible(vis);
    vec4 list[MAX_LIST];
    for(int j=0;j<MAX_LIST;j++) list[j]=vec4(0.0);
    int n=0;
    for(int j=0;j<MAX_CLUSTERS;j++){
        if(j>=nVis) break;
        list[n]=vec4(blockCentre(viewToAnchor(vis[j].xyz)),min(vis[j].w,64.0));
        n++;
    }
#ifdef LIGHT_MEMORY
    // 2+3. remembered lights that were not seen again this frame
    vec3 shift=floor(previousCameraPosition)-floor(cameraPosition);  // integer -> exact
    for(int i=0;i<32;i++){
        if(i>=LIGHT_CACHE_SIZE) break;
        vec4 e=texelFetch(colortex9,ivec2(i,int(viewHeight)-1),0);
        if(e.w<=0.0||any(isnan(e))) continue;
        vec3 a=e.xyz+shift;
        if(length(a-(cameraPosition-floor(cameraPosition)))>float(LIGHT_MEMORY_RANGE)) continue;
        bool dup=false;
        for(int j=0;j<MAX_LIST;j++){
            if(j>=n) break;
            if(distance(list[j].xyz,a)<1.25){
                // seen again: merge into ONE light (no double counting).
                // Partly visible (clipped at the screen edge / partly hidden): keep the remembered
                // centre. Fully visible: take the new measurement. Size = largest ever seen.
                list[j].xyz=blockCentre(a);                  // identical block centre either way
                list[j].w=max(list[j].w,e.w);
                dup=true;break;
            }
        }
        if(dup) continue;
        if(!stillThere(a)) continue;                                 // broken / removed
        if(n<MAX_LIST){list[n]=vec4(a,e.w);n++;}
    }
#endif

    if(rowCache){
        // keep the first LIGHT_CACHE_SIZE entries, closest first
        vec3 cam=cameraPosition-floor(cameraPosition);
        for(int j=0;j<MAX_LIST;j++){
            if(j>=n) break;
            float dj=distance(list[j].xyz,cam);
            int rank=0;
            for(int k=0;k<MAX_LIST;k++){
                if(k>=n) break;
                float dk=distance(list[k].xyz,cam);
                if(dk<dj||(dk==dj&&k<j)) rank++;
            }
            if(rank==px.x){outLight=list[j];return;}
        }
        return;
    }

    // 4. active list for composite2 (view space), ranked like v4.2: large and close lights first
    for(int j=0;j<MAX_LIST;j++){
        if(j>=n) break;
        vec3 vj=anchorToView(list[j].xyz);
        float sj=min(list[j].w,24.0)/(1.0+dot(vj,vj)*0.02);
        int rank=0;
        for(int k=0;k<MAX_LIST;k++){
            if(k>=n) break;
            vec3 vk=anchorToView(list[k].xyz);
            float sk=min(list[k].w,24.0)/(1.0+dot(vk,vk)*0.02);
            if(sk>sj||(sk==sj&&k<j)) rank++;
        }
        if(rank==px.x){outLight=vec4(vj,list[j].w);return;}
    }
}
