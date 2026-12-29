#version 330 compatibility
// Pass 0: lighting of opaque geometry + sky (giant star / black hole / stars)    -> colortex3
//         reflection parameters for puddles / polished blocks / LabPBR surfaces -> colortex8
// (Water / glass surfaces are shaded in composite2, clouds in composite3.)
// v3.4: block lights (torches, lanterns, glowstone, lava) and the held light cast NO screen-space
// shadows any more and use no derivative-based light direction: smooth per-pixel falloff only.
#include "/lib/settings.glsl"
#include "/lib/distort.glsl"
#include "/lib/noise.glsl"
#include "/lib/encode.glsl"

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D colortex7;
uniform sampler2D colortex14;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 cameraPosition;
uniform int moonPhase;
uniform int worldTime;
uniform int isEyeInWater;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform ivec2 eyeBrightnessSmooth;
uniform float rainStrength;
uniform float wetness;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/sky.glsl"
#include "/lib/lightcolor.glsl"
#include "/lib/clouds.glsl"
#include "/lib/preset.glsl"

in vec2 uv;

/* RENDERTARGETS: 3,8 */
layout(location=0) out vec4 hdr;
layout(location=1) out vec4 reflParams;   // r = F0, g = roughness, b = puddle (normal -> up), a = metal

/*
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA16;
const int colortex3Format = RGBA16F;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA8;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA8;
const int colortex8Format = RGBA8;
const int colortex10Format = RGBA8;
const int colortex12Format = RGBA16F;
const int colortex13Format = RG16F;
const int colortex15Format = RGBA16F;
const vec4 colortex1ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex2ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex4ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex5ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex7ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex8ClearColor = vec4(0.0,0.0,0.0,0.0);
const vec4 colortex10ClearColor = vec4(0.0,0.0,0.0,0.0);
const bool colortex12Clear = false;
const vec4 colortex13ClearColor = vec4(0.0,0.0,0.0,0.0);
const bool colortex15Clear = false;
const int colortex11Format = RGBA8;
const int colortex9Format = RGBA16F;
const int colortex14Format = RGBA16F;
const vec4 colortex9ClearColor = vec4(0.0,0.0,0.0,0.0);
const bool colortex14Clear = false;      // row 1 = light cache (Temporal Light Memory)
const vec4 colortex11ClearColor = vec4(0.0,0.0,0.0,0.0);
*/
// Smoothed rain wetness: puddles form over ~1 min and dry over ~2 min.
const float wetnessHalflife = 300.0;
const float drynessHalflife = 600.0;

#define MAT_LEAVES 2
#define MAT_PLANT 3
#define MAT_ENTITY 4
#define MAT_HAND 5
#define MAT_EMISSIVE 6
#define MAT_LIGHTSRC 12
#define MAT_LAVA 7
#define MAT_ICE 8
#define MAT_POLISHED 9
#define MAT_DOOR 10
#define MAT_ORE 11

vec3 ray(vec2 q){
    vec4 eye=gbufferProjectionInverse*vec4(q*2.0-1.0,-1.0,1.0);
    return normalize(eye.xyz/eye.w);
}
vec3 reconstruct(vec2 t,float depth){
    vec4 v=gbufferProjectionInverse*vec4(vec3(t,depth)*2.0-1.0,1.0);
    return v.xyz/v.w;
}
bool badValue(float x){return isnan(x)||isinf(x)||x<0.0;}
bool badValue3(vec3 x){return any(isnan(x))||any(isinf(x))||any(lessThan(x,vec3(0.0)));}

vec3 toScreen(vec3 v){
    vec4 c=gbufferProjection*vec4(v,1.0);
    return c.xyz/c.w*0.5+0.5;
}

// ---- GTAO (ground-truth ambient occlusion, Jimenez et al. 2016) ----
// For each screen slice the highest horizon on both sides is found in the depth buffer and the
// cosine-weighted visible arc is integrated analytically against the projected SMOOTH normal.
// Radius is in blocks (constant at any distance) and the result fades out with distance.
// Deep contact shadows in corners, under stairs, along ceilings and at the feet of mobs.
float gtao(vec2 t,vec3 p,vec3 n,bool opaqueOnly){
#ifdef SSAO_ENABLED
    float dist=length(p);
    float fade=1.0-smoothstep(SSAO_FADE_DISTANCE*0.6,SSAO_FADE_DISTANCE,dist);
    if(fade<=0.0) return 1.0;
    float R=SSAO_RADIUS;
    float pxPerBlock=gbufferProjection[1][1]*viewHeight*0.5/max(dist,0.05);
    float radiusPx=clamp(R*pxPerBlock,3.0,96.0);
    vec2 pixel=1.0/vec2(viewWidth,viewHeight);
    vec3 V=normalize(-p);
    float jit=ign(gl_FragCoord.xy);
    float jit2=hash21(gl_FragCoord.xy+17.0);
    float vis=0.0;
    for(int s=0;s<GTAO_SLICES;s++){
        float phi=(float(s)+jit)/float(GTAO_SLICES)*3.14159265;
        vec2 dir=vec2(cos(phi),sin(phi));
        vec3 dirV=vec3(dir,0.0);
        vec3 orthoDir=dirV-dot(dirV,V)*V;
        vec3 axis=cross(dirV,V);
        vec3 projN=n-axis*dot(n,axis);
        float projLen=length(projN);
        if(projLen<1e-4) continue;
        float sgnN=(dot(orthoDir,projN)>=0.0)?1.0:-1.0;
        float cosN=clamp(dot(projN,V)/projLen,0.0,1.0);
        float nAng=sgnN*acos(cosN);
        float hc0=-1.0,hc1=-1.0;                                   // horizon cosines (-dir / +dir)
        for(int k=0;k<GTAO_STEPS;k++){
            float f=(float(k)+jit2)/float(GTAO_STEPS);
            float r=max(f*f*radiusPx,1.0+float(k));
            for(int side=0;side<2;side++){
                float sg=(side==0)?-1.0:1.0;
                vec2 st=t+dir*sg*r*pixel;
                if(any(lessThan(st,vec2(0.001)))||any(greaterThan(st,vec2(0.999)))) continue;
                float sd=opaqueOnly?texture(depthtex1,st).r:texture(depthtex0,st).r;
                if(sd>=1.0) continue;
                vec3 dv=reconstruct(st,sd)-p;
                float l=length(dv);
                if(l<1e-4) continue;
                float c=dot(dv/l,V);
                float w=1.0-smoothstep(R*0.6,R*1.4,l);              // distant samples do not occlude
                c=mix(-1.0,c,w);
                if(side==0) hc0=max(hc0,c); else hc1=max(hc1,c);
            }
        }
        float h0=-acos(clamp(hc0,-1.0,1.0));
        float h1= acos(clamp(hc1,-1.0,1.0));
        h0=nAng+max(h0-nAng,-1.57079633);
        h1=nAng+min(h1-nAng, 1.57079633);
        float sinN=sin(nAng);
        float arc=0.25*(-cos(2.0*h0-nAng)+cosN+2.0*h0*sinN)
                 +0.25*(-cos(2.0*h1-nAng)+cosN+2.0*h1*sinN);
        vis+=projLen*arc;
    }
    vis=clamp(vis/float(GTAO_SLICES),0.0,1.0);
    float ao=pow(vis,SSAO_STRENGTH);
    return mix(1.0,ao,fade);
#else
    return 1.0;
#endif
}

// ---- smooth direction towards nearby block lights ----
// The light map is sampled on a ring around the point (in the surface plane, `radius` blocks,
// projected to the screen). The light map VALUES are continuous across the triangle diagonal,
// so this wide finite difference is a smooth field (unlike dFdx/dFdy, which are constant per
// triangle). Samples on other surfaces are faded out.
// Ray-marched block-light shadow + stained-glass tint (v3.6).
// The ray runs from the surface to the estimated light position through the depth buffer.
// Occluders: opaque depth (depthtex1); torches themselves and the first-person hand are ignored.
// Every time the ray passes through a glass / stained-glass / ice surface (depthtex0 in front of
// depthtex1) the light is multiplied by that glass' colour from colortex5.
// occlude=false: only the glass tint is applied (held light).
// v3.9: ray-marched block-light shadow with three safety filters against false hits.
// (In v3.7 a ray skimming a flat floor at a shallow angle sampled that same floor, saw a tiny
//  depth difference and called it an occluder -> black blobs in the middle of open floors.)
//  1) Height filter: an occluder must stand at least BLOCK_SHADOW_MIN_HEIGHT above the plane of
//     the receiving surface. The floor itself (and anything coplanar with it) can never occlude.
//  2) Thickness window: the depth difference must lie between a minimum (grows with distance,
//     covers depth-buffer precision) and a maximum (an object far in front is not "touching"
//     the ray, it is just in front of it on screen).
//  3) Ray length: the ray only looks BLOCK_SHADOW_RANGE blocks towards the light, and an occluder
//     found far along the ray casts a weaker shadow (smooth fade-out with distance).
// The stained-glass tint is unchanged. occlude=false: glass tint only (held light).
vec3 marchBlockLight(vec3 p,vec3 recvN,vec3 Lpos,int steps,float jit,bool occlude){
    vec3 d=Lpos-p;
    float len=length(d);
    vec3 trans=vec3(1.0);
    if(len<0.05) return trans;
    vec3 dir=d/len;
    float range=occlude?min(len-0.55,BLOCK_SHADOW_RANGE):len*0.92;  // stop half a block before the light centre
    if(range<=0.05) return trans;
    // v4.4: lights behind the camera / off screen. The occluders that shadow this pixel lie on the
    // segment pixel -> light, i.e. along -shadowDir (shadowDir = light -> pixel). Only the part of
    // that segment that is visible on screen can be tested, so the segment is CLIPPED to the
    // visible frustum and all steps are spent there (v4.3 spread the steps over the whole segment
    // and stopped at the first off-screen sample, so goats and walls lost their shadows).
    if(occlude){
        float lo=0.0,hi=range;
        vec3 qe=p+dir*hi;
        vec3 se=toScreen(qe);
        bool endIn=(qe.z<-0.15)&&all(greaterThan(se.xy,vec2(0.0)))&&all(lessThan(se.xy,vec2(1.0)));
        if(!endIn){
            for(int b=0;b<10;b++){
                float m=0.5*(lo+hi);
                vec3 qm=p+dir*m;
                vec3 sm=toScreen(qm);
                bool inF=(qm.z<-0.15)&&all(greaterThan(sm.xy,vec2(0.0)))&&all(lessThan(sm.xy,vec2(1.0)));
                if(inF) lo=m; else hi=m;
            }
            range=lo;
        }
        if(range<=0.05) return trans;
    }
    float prevSide=0.0;
    float stepL=range/float(steps);
    for(int i=0;i<128;i++){
        if(i>=steps) break;
        float t=(float(i)+jit)*stepL;
        vec3 q=p+dir*t;
        if(q.z>-0.1) break;                                     // ray passes behind the camera
        vec3 s=toScreen(q);
        if(any(lessThan(s.xy,vec2(0.0)))||any(greaterThan(s.xy,vec2(1.0)))||s.z<0.0) break;
        vec4 lmS=texture(colortex1,s.xy);
        int mS=int(lmS.b*255.0+0.5);
        if(mS==MAT_HAND) continue;
        float s0=texture(depthtex0,s.xy).r,s1=texture(depthtex1,s.xy).r;
        // ---- stained glass between the point and the light ----
        if(s0<s1&&texture(colortex4,s.xy).a>0.1){
            float side=sign(reconstruct(s.xy,s0).z-q.z);
            if(prevSide!=0.0&&side!=prevSide){
                vec4 tg=texture(colortex5,s.xy);
                int k=int(tg.a*4.0+0.5);
                if(k==KIND_STAINED||k==KIND_GLASS||k==KIND_ICE) trans*=tg.rgb*tg.rgb;
            }
            prevSide=side;
        }
        // ---- opaque occluder (with the safety filters) ----
        if(occlude&&s1<1.0&&mS!=MAT_EMISSIVE&&mS!=MAT_LAVA&&mS!=MAT_LIGHTSRC){
            vec3 o=reconstruct(s.xy,s1);
            float diff=o.z-q.z;                                     // >0: geometry in front of the ray point
            float minThick=0.04+0.004*(-q.z);                       // depth precision grows with distance
            float maxThick=clamp(stepL*2.5,0.25,0.80);
            float height=dot(o-p,recvN);                            // height above the receiving surface
            if(diff>minThick&&diff<maxThick&&height>BLOCK_SHADOW_MIN_HEIGHT){
                float fade=1.0-smoothstep(BLOCK_SHADOW_RANGE*0.6,BLOCK_SHADOW_RANGE,t);   // far occluders: weaker shadow
                return trans*(1.0-fade);
            }
        }
    }
    return trans;
}
// ---- v4.2: screen-space point lights ----
// composite / composite1 extract the visible light-source blocks into colortex14 (row 0, one texel
// per light: exact view-space centre + pixel weight). For every pixel each light contributes with
// its EXACT direction and distance; a ray is cast from the pixel to the light centre through the
// depth buffer for the drop shadow. Brightness itself still comes from the vanilla light map,
// the point lights only distribute it (direction + shadow), so nothing gets darker or brighter
// than vanilla where no light is visible on screen.
float pointLightWindow(float dist){
    // inverse-square-like falloff that reaches 0 at the vanilla light range (~15 blocks)
    float x=clamp(1.0-dist/15.0,0.0,1.0);
    return x*x/(1.0+dist*dist*0.08);
}
vec3 pointLightRay(vec3 p,vec3 ng,vec3 Lpos,float jit){
    vec3 o=p+ng*0.05;
    int st=max(BLOCK_SHADOW_STEPS/2,16);
    vec3 vis=marchBlockLight(o,ng,Lpos,st,jit,true);
#if BLOCK_SHADOW_STEPS>=32
    if(BLOCK_SHADOW_SOFTNESS>0.0){
        // two rays to opposite edges of the light: soft penumbra growing with distance
        vec3 dl=normalize(Lpos-p);
        vec3 t1=normalize(cross(dl,abs(dl.y)<0.9?vec3(0.0,1.0,0.0):vec3(1.0,0.0,0.0)));
        vec3 t2=cross(dl,t1);
        float a=jit*6.2831853;
        vec3 off=(t1*cos(a)+t2*sin(a))*0.25*BLOCK_SHADOW_SOFTNESS;
        int s2=max(BLOCK_SHADOW_STEPS/3,12);
        vis=(vis*2.0+marchBlockLight(o,ng,Lpos+off,s2,fract(jit+0.5),true)
                    +marchBlockLight(o,ng,Lpos-off,s2,fract(jit+0.25),true))*0.25;
    }
#endif
    return vis;
}
// Returns the shading factor for the vanilla block light (1 = unchanged). Outputs the dominant
// light direction (for relief / mob shading), the stained-glass tint and how well the visible
// lights explain the light-map value at this pixel (coverage, 0 = fall back to plain light map).
// v4.3 approach 2: pseudo light. Depth-aware light-map gradient (v4.0) -> direction, vanilla
// falloff (1 level per block) -> distance. Only used where the listed (visible + remembered) lights
// do not explain the light map, i.e. for light sources that were never seen.
vec3 blockLightDir(vec3 p,vec3 ng,float l0,bool anySurface){
    // v4.0: depth-aware sampling. Only samples that lie on the SAME surface as the centre pixel
    // count: similar linear depth, the same facing (geometric normal) and on the same plane.
    // Light-map values seen across a step edge, on a wall in front or in a hole behind are
    // ignored, so the light direction no longer bends at step borders (no dark haze there).
    vec3 t1=normalize(cross(ng,abs(ng.y)<0.9?vec3(0.0,1.0,0.0):vec3(1.0,0.0,0.0)));
    vec3 t2=cross(ng,t1);
    vec3 g=vec3(0.0);
    float wsum=0.0;
    float zc=-p.z;                                             // linear depth of the centre
    for(int ring=0;ring<2;ring++){
        float radius=(ring==0)?0.7:1.6;
        for(int i=0;i<8;i++){
            float a=(float(i)+0.5*float(ring))*0.78539816;
            vec3 o=t1*cos(a)+t2*sin(a);
            vec3 q=p+o*radius;
            vec3 s=toScreen(q);
            if(any(lessThan(s.xy,vec2(0.002)))||any(greaterThan(s.xy,vec2(0.998)))) continue;
            float sd=texture(depthtex1,s.xy).r;
            if(sd>=1.0) continue;
            vec3 qs=reconstruct(s.xy,sd);
            float w;
            if(anySurface){
                w=1.0;
            }else{
                // 1) linear depth: reject samples whose depth differs much from the expected one
                float zExp=-q.z,zS=-qs.z;
                float dz=abs(zS-zExp)/max(zc,0.5);
                float wDepth=1.0-smoothstep(0.03,0.10,dz);
                // 2) same plane: distance of the sample from the centre's surface plane
                float plane=abs(dot(qs-p,ng));
                float wPlane=1.0-smoothstep(0.08,0.30,plane);
                // 3) same facing: the sample's own smooth normal must match
                vec3 ngS=gbGeoNormal(texture(colortex2,s.xy));
                float wFace=smoothstep(0.80,0.97,dot(ngS,ng));
                w=wDepth*wPlane*wFace;
            }
            if(w<=0.001) continue;
            float li=texture(colortex1,s.xy).r;
            g+=o*(li-l0)/radius*w;
            wsum+=w;
        }
    }
    if(wsum<0.5) return ng;                                    // too few valid samples: no direction
    g/=wsum*0.5;
    // vanilla light drops 1/15 per block
    return normalize(ng*0.6+g*15.0);
}

// Returns the shading factor for the vanilla block light (1 = unchanged). Outputs the dominant
// light direction (for relief / mob shading), the stained-glass tint and how well the lights
// explain the light-map value at this pixel (coverage, 0 = fall back to plain light map).
// Lights: row 0 of colortex14 = lights visible now + remembered lights (Temporal Light Memory),
// plus one pseudo light for light that none of them explains.
float pointLightShade(vec3 p,vec3 ng,float blockL,bool doShadow,out vec3 domDir,out vec3 tint,out float coverage){
    domDir=ng;tint=vec3(1.0);coverage=0.0;
    float acc=0.0,wsum=0.0,predMax=0.0;
    vec3 dsum=vec3(0.0),tsum=vec3(0.0);
    float jit=ign(gl_FragCoord.xy);
#ifdef BLOCK_LIGHT_SHADOWS
    for(int i=0;i<8;i++){
        if(i>=MAX_POINT_LIGHTS) break;
        vec4 L=texelFetch(colortex14,ivec2(i,0),0);
        if(L.w<=0.0||any(isnan(L))) continue;
        vec3 v=L.xyz-p;
        float dist=length(v);
        if(dist>15.0||dist<1e-3) continue;
        vec3 dir=v/dist;
        float w=pointLightWindow(dist);
        // vanilla light level this light alone would give here (torch 14, lantern/glowstone 15)
        predMax=max(predMax,clamp((14.5-dist*1.15)/15.0,0.0,1.0));
        float ndl=max(dot(ng,dir),0.0);
        vec3 vis=vec3(1.0);
        if(doShadow&&ndl>0.0) vis=pointLightRay(p,ng,L.xyz,fract(jit+float(i)*0.618));
        float visL=dot(vis,vec3(0.2126,0.7152,0.0722));
        acc+=w*ndl*visL;
        wsum+=w;
        dsum+=dir*w*(0.2+ndl*visL);
        tsum+=vis*w*ndl;
    }
#endif
    float ratio=1.0;
    if(wsum>1e-5){
        coverage=smoothstep(0.55,0.90,predMax/max(blockL,0.03));
        domDir=normalize(dsum+ng*1e-3);
        float tL=dot(tsum,vec3(0.2126,0.7152,0.0722));
        if(tL>1e-4) tint=tsum/tL;
        ratio=acc/wsum;                                          // 0 = facing away / shadowed, 1 = fully lit
    }
#if defined(PSEUDO_LIGHTS)&&defined(BLOCK_LIGHT_SHADOWS)
    // ---- approach 2: unseen light source behind / around -> one virtual light ----
    float residual=(1.0-coverage)*smoothstep(0.30,0.55,blockL);
    if(residual>0.02){
        vec3 Lv=blockLightDir(p,ng,blockL,false);
        // v4.6: if the estimated light direction leads to lava (area light), no sharp shadow:
        // lava lights its surroundings softly (light map + GTAO only).
        {
            float lightDistL=clamp((0.933-blockL)*15.0+0.5,0.6,14.0);
            for(int k=1;k<=6;k++){
                vec3 q=p+Lv*(lightDistL+1.0)*float(k)/6.0;
                if(q.z>-0.1) break;
                vec3 sq=toScreen(q);
                if(any(lessThan(sq.xy,vec2(0.0)))||any(greaterThan(sq.xy,vec2(1.0)))) break;
                if(int(texture(colortex1,sq.xy).b*255.0+0.5)==MAT_LAVA){residual=0.0;break;}
            }
        }
        float conf=smoothstep(0.02,0.15,1.0-dot(Lv,ng));        // gradient found (not just the normal)
        if(conf>0.0&&residual>0.02){
            float lightDist=clamp((0.933-blockL)*15.0+0.5,0.6,14.0);
            vec3 Lpos=p+Lv*lightDist;
            float ndl=max(dot(ng,Lv),0.0);
            vec3 vis=vec3(1.0);
            if(doShadow&&ndl>0.0) vis=pointLightRay(p,ng,Lpos,fract(jit+0.333));
            float visL=dot(vis,vec3(0.2126,0.7152,0.0722));
            float rP=ndl*visL;
            float k=residual*conf*PSEUDO_LIGHT_STRENGTH;
            ratio=(coverage>0.0)?mix(ratio,rP,k/(coverage+k)):rP;
            domDir=normalize(mix(domDir,Lv,k/(coverage+k+1e-4)));
            coverage=max(coverage,k);
        }
    }
#endif
    return ratio;
}
// Micro shadowing from normal + AO (Chan 2018): small crevices and bumps that face away from
// the light fall into shadow. Uses the geometric normal and the texture AO only - no derivatives.
float microShadow(vec3 ng,vec3 L,float texAO){
#ifdef MICRO_SHADOWS
    float ap=texAO*texAO;
    return clamp(abs(dot(ng,L))+2.0*ap-1.0,0.0,1.0);
#else
    return 1.0;
#endif
}
// Relief term: how much more / less a bumped texel faces the light than the flat surface.
// Exactly 1.0 on a flat surface, so the large-scale light direction can never print a pattern.
float bumpRelief(vec3 n,vec3 ng,vec3 L){
    return clamp(1.0+(dot(n,L)-dot(ng,L))*1.6,0.25,1.6);
}

float hgPhaseL(float c,float g){
    float g2=g*g;
    return (1.0-g2)/pow(max(1.0+g2-2.0*g*c,1e-4),1.5);
}
float puddleNoise(vec2 p){
    return vnoise(p*0.07)*0.55+vnoise(p*0.19+7.1)*0.30+vnoise(p*0.61+3.3)*0.15;
}
// GGX specular (normalised), V = towards the camera.
float ggx(vec3 N,vec3 V,vec3 L,float rough,float F0){
    vec3 H=normalize(L+V);
    float NdH=max(dot(N,H),0.0),NdL=max(dot(N,L),0.0),NdV=max(dot(N,V),1e-3);
    float a=max(rough*rough,0.002),a2=a*a;
    float dd=NdH*NdH*(a2-1.0)+1.0;
    float D=a2/(3.14159265*dd*dd);
    float k=a*0.5;
    float G=(NdL/(NdL*(1.0-k)+k))*(NdV/(NdV*(1.0-k)+k));
    float F=F0+(1.0-F0)*pow(1.0-max(dot(H,V),0.0),5.0);
    return min(D*G*F/(4.0*NdV),60.0);
}

void main(){
    float d0=texture(depthtex0,uv).r;
    float d1=texture(depthtex1,uv).r;
    vec4 wData=texture(colortex4,uv);
    int kind=int(texture(colortex5,uv).a*4.0+0.5);
    bool transPix=wData.a>0.1&&d0<d1;
    bool waterPix=transPix&&kind==KIND_WATER;
    reflParams=vec4(0.0);

    float d=transPix?d1:d0;
    // Sky only where the depth buffer is exactly empty (1.0).
    if(d>=1.0){
        vec3 dirV=ray(uv);
        vec3 skyc=(d0>=1.0)?skyEx(dirV,SKY_MODE_FULL):skyReflection(dirV);
        float daylight=getDaylight();
        vec3 rainFog=getAmbientColor(daylight)*1.3;
        float eyeSkyS=smoothstep(0.30,0.75,float(eyeBrightnessSmooth.y)/240.0);
        skyc=mix(skyc,rainFog,rainStrength*eyeSkyS*0.35*RAIN_FOG);
        if(badValue3(skyc)) skyc=vec3(0.0);
        hdr=vec4(max(skyc,vec3(0.0)),1.0);
        return;
    }

    vec3 eye=reconstruct(uv,d);
    vec3 V=normalize(eye);
    vec4 raw=texture(colortex0,uv);
    vec4 lmd=texture(colortex1,uv);
    vec4 nData=texture(colortex2,uv);
    vec4 spec=texture(colortex7,uv);
    vec3 n=gbDetailNormal(nData);                  // normal map / auto bump
    vec3 ng=gbGeoNormal(nData);                    // smooth vertex normal
    if(lmd.b<=0.0){n=vec3(0.0,0.0,1.0);ng=n;}
    float blockL=lmd.r;
    float skyL=(lmd.b>0.0)?lmd.g:1.0;
    int mat=int(lmd.b*255.0+0.5);
    if(mat==5){
        // v3.7: first-person hand / held item follows the light around the player:
        // sky light from the (smoothed) eye brightness, block light from the vanilla light map
        // plus the held light source itself, so it sinks into dark caves like the surroundings.
        float eyeSkyH=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
        float eyeBlkH=clamp(float(eyeBrightnessSmooth.x)/240.0,0.0,1.0);
        skyL=min(skyL,mix(skyL,eyeSkyH,0.7));
        float heldL=float(max(heldBlockLightValue,heldBlockLightValue2))/15.0;
        blockL=max(blockL*0.6+eyeBlkH*0.4,heldL*0.85);
    }
    float texAO=(lmd.b>0.0)?lmd.a:1.0;
    bool isHand=(mat==MAT_HAND);
    bool isFoliage=(mat==MAT_LEAVES||mat==MAT_PLANT);
    bool isEntity=(mat==MAT_ENTITY);

    vec3 rel=(gbufferModelViewInverse*vec4(eye,1.0)).xyz;
    vec3 wpos=rel+cameraPosition;
    vec3 nW=normalize(mat3(gbufferModelViewInverse)*n);

    float daylight=getDaylight();
    vec3 lightDir=normalize(daylight>0.5?sunPosition:moonPosition);
    vec3 lw=normalize(mat3(gbufferModelViewInverse)*lightDir);
    vec3 direct=getDirectColor(daylight);
    vec3 ambient=getAmbientColor(daylight);

    // sky light: steep curve -> no sky light leaking through block seams into closed rooms
    ambient*=skyL*skyL*smoothstep(0.0,0.25,skyL);
    ambient+=vec3(0.010,0.011,0.014)*CAVE_MIN_LIGHT;
    direct*=smoothstep(0.30,0.65,skyL);
    direct*=cloudShadow(wpos,lw);

    vec3 nL=n,ngL=ng;
    if(isFoliage&&dot(ng,lightDir)<0.0){nL=-n;ngL=-ng;}
    float NdotL=dot(nL,lightDir);
    float lambert=isFoliage?(max(NdotL,0.0)*0.6+0.4):max(NdotL,0.0);
    if(isHand) lambert=0.25+0.75*max(NdotL,0.0);             // soft, no hard terminator on the hand
    float shade;
    if(isHand) shade=shadowHard(vec3(0.0));
    else       shade=shadowAt(eye,ngL,lightDir);           // shadow map offsets use the smooth normal
    if(isFoliage&&dot(ngL,lightDir)<=0.0) shade=shadowHard(rel+nW*0.05);
    if(badValue(shade)) shade=1.0;
    vec3 shTint=isHand?vec3(1.0):shadowTint(eye,ngL);
    // micro shadows of the bumps for the sun / moon (not on the hand)
    if(!isHand&&!isFoliage) shade*=microShadow(ng,lightDir,texAO);

    bool opaquePoint=transPix||(d0>=d1);
    // GTAO on blocks and mobs; the first-person hand keeps simple, flat lighting
    float occlusion=isHand?0.85:gtao(uv,eye,ng,opaquePoint)*texAO;
    // v4.1: right in front of the camera (grazing floor) the AO is lifted, no black crush
    float nearLift=1.0-smoothstep(1.5,3.0,-eye.z);
    occlusion=max(occlusion,0.70*nearLift);

    // ---- Underwater lighting: Beer-Lambert + caustics ----
    bool eyeInWater=(isEyeInWater==1);
    bool submerged=eyeInWater?!waterPix:waterPix;
    if(submerged){
        float depthW=3.0;
        if(waterPix){
            vec3 surf=(gbufferModelViewInverse*vec4(reconstruct(uv,d0),1.0)).xyz+cameraPosition;
            depthW=surf.y-wpos.y;
        }
        depthW=max(depthW,0.001);
        float lightY=max(lw.y,0.2);
        direct*=exp(-waterAbsorb()*depthW/lightY);
        ambient*=exp(-waterAbsorb()*depthW);
#ifdef WATER_CAUSTICS
        float NdotLw=max(dot(nW,lw),0.0);
        float facing=smoothstep(0.25,0.85,NdotLw)*smoothstep(0.30,0.80,nW.y);
        float blurC=(1.0+depthW*0.12)*CAUSTICS_SOFTNESS;
        vec2 surfXZ=wpos.xz+lw.xz/lightY*depthW;
        float cst=caustics(surfXZ,max(depthW,0.3),frameTimeCounter*WAVE_SPEED,blurC);
        cst=pow(max(cst,0.0),CAUSTICS_CONTRAST)*0.85;
        float fadeC=CAUSTICS_STRENGTH*facing*exp(-depthW*0.08)*(1.0-smoothstep(24.0,72.0,length(eye)));
        direct*=max(mix(1.0,cst,fadeC),0.0);
#endif
    }

    vec3 albedo=pow(max(raw.rgb,vec3(0.0)),vec3(2.2));

    float rough=1.0,F0=0.04,metal=0.0;
    if(dot(spec,spec)>1e-6){
        rough=(1.0-spec.r)*(1.0-spec.r);
        if(spec.g*255.0>229.5){metal=1.0;F0=0.9;}
        else F0=max(spec.g,0.02);
    }
    float sssSpec=(spec.b*255.0>64.5)?(spec.b*255.0-65.0)/190.0:0.0;

    // ---- weather masks (v3.5): no rain effects where the sky cannot be seen ----
    // pixel: its own sky light (0 underground / indoors); camera: sky light around the player
    float eyeSkyW=smoothstep(0.30,0.75,float(eyeBrightnessSmooth.y)/240.0);
    float pixSkyW=smoothstep(0.55,0.85,skyL);
    float rainHere=rainStrength*eyeSkyW*pixSkyW;

    // ---- rain: wet surfaces and puddles ----
    float puddle=0.0;
    float outdoor=smoothstep(0.80,0.95,skyL)*(submerged?0.0:1.0);
    float wet=clamp(wetness,0.0,1.0)*outdoor;
    if(wet>0.001&&!isHand&&mat!=MAT_ENTITY&&mat!=MAT_LAVA){
#ifdef PUDDLES
        if(nW.y>0.9&&!isFoliage){
            float pn=puddleNoise(wpos.xz);
            puddle=clamp((pn-(1.0-0.62*wet*PUDDLE_AMOUNT))*8.0,0.0,1.0)*smoothstep(0.9,0.98,nW.y);
        }
#endif
        float porosity=0.6;
        if(spec.b*255.0<64.5&&spec.b>0.0) porosity=spec.b*255.0/64.0;
        if(mat==MAT_POLISHED) porosity=0.0;
        albedo*=mix(1.0,mix(1.0,0.55,porosity),wet*0.8*WET_DARKENING);
        albedo*=mix(1.0,0.75,puddle);
        rough=mix(rough,rough*0.45,wet);
        rough=mix(rough,0.02,puddle);
        F0=mix(F0,0.02,puddle);
        if(puddle>0.0) n=normalize(mix(n,mat3(gbufferModelView)*vec3(0.0,1.0,0.0),puddle));
    }

    // ---- block light: smooth per-pixel falloff, no shadows, no direction from derivatives ----
    vec3 blCol=kelvinRGB(float(BLOCKLIGHT_TEMP));
    float blI=blockLightCurve(blockL);
    // ---- held light: distance from the hand + smooth Lambert, no shadows ----
    float hI=0.0;
    vec3 handPos=vec3(0.28,-0.22,-0.15);                         // right hand, view space
    vec3 toHand=handPos-eye;
    float handDist=length(toHand);
    vec3 Lh=toHand/max(handDist,1e-3);
#ifdef HANDHELD_LIGHT
    float held=float(max(heldBlockLightValue,heldBlockLightValue2))/15.0;
    if(held>0.0&&!isHand){
        float range=held*15.0*HANDHELD_RANGE;
        float x=clamp(1.0-handDist/max(range,0.01),0.0,1.0);
        hI=x*x*(3.0-2.0*x)*x*held*1.4*BLOCKLIGHT_STRENGTH;      // smooth, reaches 0 at the range
        // v4.1: extra warm pool of light on the ground right at the player's feet
        float feet=(1.0-smoothstep(1.5,4.0,length(eye)))*smoothstep(0.3,0.9,nW.y);
        hI+=feet*held*0.45*BLOCKLIGHT_STRENGTH;
        hI*=0.25+0.75*max(dot(n,Lh),0.0);
    }
#endif
    // ---- v4.2: block light from the extracted screen-space point lights ----
    float blShade=1.0;
    vec3 blTint=vec3(1.0);
    bool isLightBlock=(mat==MAT_LIGHTSRC||mat==MAT_LAVA||mat==MAT_EMISSIVE);
    if(!isHand&&!isLightBlock&&blI>0.003&&length(eye)<64.0){
        vec3 Lb=ng;
        float camDist=length(eye);
        bool doShadow=false;
#ifdef BLOCK_LIGHT_SHADOWS
        doShadow=camDist<BLOCK_SHADOW_DISTANCE;
#endif
        vec3 tintP;float coverage;
        float ratio=pointLightShade(eye,ng,blockL,doShadow,Lb,tintP,coverage);
        // faces towards the light: full; away / shadowed: down to the floor value
        float floorB=mix(BLOCK_SHADOW_FLOOR,max(BLOCK_SHADOW_FLOOR,0.60),nearLift);   // lifted near the camera
        float fadeD=(1.0-smoothstep(BLOCK_SHADOW_DISTANCE*0.7,BLOCK_SHADOW_DISTANCE,camDist))*BLOCK_SHADOW_STRENGTH;
        float shadeP=mix(floorB,1.15,smoothstep(0.0,1.0,ratio));
        float k=coverage*clamp(fadeD,0.0,1.0);
        blShade=mix(1.0,shadeP,k);                               // no light on screen -> plain light map
        blTint=mix(vec3(1.0),tintP,k);
        if(isEntity){
            // soft wrap shading along the body + rim light around the silhouette
            float wrapL=0.5+0.5*dot(n,Lb);
            float soft=0.30+0.70*wrapL*wrapL;
            float rim=pow(1.0-max(dot(n,-V),0.0),3.0)*(0.4+0.6*wrapL);
            blShade*=mix(1.0,soft+rim*0.9,ENTITY_SHADING);
        }else{
            blShade*=bumpRelief(n,ng,Lb)*mix(1.0,microShadow(ng,Lb,texAO),0.85);
        }
    }
    // held light: no opaque shadows (smooth), but tinted when shining through stained glass
    vec3 hTint=vec3(1.0);
#ifdef BLOCK_LIGHT_SHADOWS
    if(hI>0.003&&!isHand&&handDist<BLOCK_SHADOW_DISTANCE) hTint=marchBlockLight(eye+ng*0.05,ng,handPos,max(BLOCK_SHADOW_STEPS/2,16),ign(gl_FragCoord.xy),false);
#endif
    float blockTotal=blI*blShade+hI;
    vec3 blockLight=blCol*(blI*blShade*blTint+hI*hTint);

    // ---- assemble ----
    vec3 diffuse=ambient*occlusion+direct*shTint*lambert*shade+blockLight*mix(1.0,occlusion,0.85);
    vec3 lit=albedo*diffuse*(1.0-metal*0.85);
    // sky-lit rim on mobs: separates them from the background
    if(isEntity) lit+=albedo*ambient*pow(1.0-max(dot(n,-V),0.0),3.0)*0.6*ENTITY_SHADING*occlusion;

#ifdef SSS
    if(isFoliage||mat==MAT_ENTITY||(sssSpec>0.0&&mat!=MAT_ICE)){
        float sssAmt=(isFoliage?1.0:(mat==MAT_ENTITY?0.25:0.0));
        sssAmt=max(sssAmt,sssSpec)*SSS_STRENGTH;
        float sssShadow=shadowHard(rel+nW*0.05);
        float fwd=hgPhaseL(dot(V,lightDir),0.55);
        lit+=albedo*direct*sssShadow*(0.12+0.35*fwd)*sssAmt;
    }
#endif
    if(mat==MAT_ICE){
        float wrap=max(dot(n,lightDir)*0.5+0.5,0.0);
        vec3 inner=albedo*vec3(0.35,0.65,1.0);
        lit+=inner*(ambient*1.2+direct*shade*wrap*0.5+blCol*blockTotal*0.5)*0.6*ICE_SSS;
    }

    // sun / moon highlight on wet and smooth surfaces
    if(rough<0.6||puddle>0.0){
        float sp=ggx(n,-V,lightDir,max(rough,0.03),F0);
        vec3 tint=(metal>0.5)?albedo:vec3(1.0);
        lit+=direct*shTint*shade*sp*tint*max(dot(n,lightDir),0.0);
    }
    // torches / lanterns / lava / held light glinting on wet ground and polished blocks.
    // Block lights have no known direction, so the glint is a smooth sheen around the mirror
    // direction (no per-triangle edges); the held light uses its real position.
    float wetSpec=max(wet*0.7,puddle);
    if(rough<0.6) wetSpec=max(wetSpec,0.6);
    if(wetSpec>0.001&&!isHand&&WET_LIGHT_REFLECTION>0.0){
        float sparkle=0.55+0.9*vnoise(wpos.xz*6.0+wpos.y*3.0);
        float rr=max(rough,0.06);
        vec3 Lsheen=normalize(n-V);
        vec3 bspec=blCol*blTint*blI*blShade*ggx(n,-V,Lsheen,rr,max(F0,0.02))*0.25;
        if(hI>0.0) bspec+=blCol*hTint*hI*ggx(n,-V,Lh,max(rough,0.035),max(F0,0.02));
        lit+=min(bspec,vec3(30.0))*wetSpec*sparkle*0.35*WET_LIGHT_REFLECTION;
    }
    reflParams=vec4(F0,rough,puddle,metal);
    if(isHand) reflParams=vec4(0.0);

    // ---- emission ----
    float emis=0.0;
    if(mat==MAT_EMISSIVE||mat==MAT_LIGHTSRC) emis=smoothstep(0.50,0.85,max(raw.r,max(raw.g,raw.b)));
    if(mat==MAT_LAVA) emis=1.5;
    if(spec.a>0.0&&spec.a<0.999) emis=max(emis,spec.a*255.0/254.0);
    lit+=albedo*emis*4.0*EMISSIVE_STRENGTH;
#ifdef HANDHELD_LIGHT
    // v4.1: a held glowstone / torch / lantern glows itself (bright, saturated pixels of the item)
    if(isHand){
        float heldE=float(max(heldBlockLightValue,heldBlockLightValue2))/15.0;
        float bright=smoothstep(0.55,0.90,max(raw.r,max(raw.g,raw.b)));
        lit+=albedo*kelvinRGB(float(BLOCKLIGHT_TEMP)+500.0)*bright*heldE*1.6*EMISSIVE_STRENGTH;
    }
#endif

    // ---- air: distance fog + rain fog + morning mist ----
    // v4.5: outdoor air (sky-coloured fog, morning mist, sunset fog) only where the sky is around:
    // mask = smoothstep(0.05, 0.40, max(pixel sky light, sky light at the player)).
    // Deep inside caves the mask is 0 at any time of day -> no bluish-white haze underground.
    // (The morning mist lies below Y 63, i.e. exactly where caves are - it was the main culprit.)
    float eyeSkyF=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
    float outdoorAir=smoothstep(0.05,0.40,max(skyL,eyeSkyF));
    if(!submerged&&outdoorAir>0.001){
        float dist=length(eye);
        float mor=morningGlow();
        float t=mod(float(worldTime),24000.0);
        float dm=min(abs(t-500.0),24000.0-abs(t-500.0));
        float mist=exp(-(dm/1500.0)*(dm/1500.0))*MORNING_MIST*min(SUNRISE_INTENSITY*1.2,1.0);
        float mistH=exp(-max(wpos.y-63.0,0.0)/6.0)*exp(-max(cameraPosition.y-wpos.y,0.0)/48.0);
        float dens=(0.0015*FOG_DENSITY*mix(1.0,0.55,mor)+rainHere*0.010*RAIN_FOG+mist*0.0035*mistH)*P_FOG;
        float fog=(1.0-exp(-dist*dens))*(0.65+0.30*max(rainHere,mist*mistH*0.5))*mix(1.0,P_FOG,0.5);
        fog=min(fog,mix(1.0,0.55,mor));
        vec3 fogCol=skyEx(V,SKY_MODE_FOG);
        fogCol=mix(fogCol,ambient*1.6+direct*0.15,rainHere*0.6);
        fogCol=mix(fogCol,fogCol*0.9+direct*0.03,mist*mistH*0.5);
        lit=mix(lit,fogCol,clamp(fog*outdoorAir,0.0,1.0));
    }
    // ---- v4.5: cave depth fog - the far end of a cave fades into deep darkness ----
    // Near-black charcoal, low density, and torch-lit surfaces, emissive blocks and glowing ores
    // are kept almost untouched so lights still read clearly in the dark.
    float caveAmt=1.0-outdoorAir;
    if(!submerged&&caveAmt>0.001&&CAVE_FOG_DENSITY>0.0){
        float dist=length(eye);
        float caveFog=1.0-exp(-max(dist-6.0,0.0)*0.035*CAVE_FOG_DENSITY);
        float keep=max(smoothstep(0.30,0.85,blockL),clamp(emis,0.0,1.0));
        caveFog*=caveAmt*0.85*(1.0-0.80*keep);
        lit=mix(lit,vec3(0.0035,0.0038,0.0045),clamp(caveFog,0.0,1.0));
    }
    if(badValue3(lit)) lit=vec3(0.0);
    hdr=vec4(max(lit,vec3(0.0)),1.0);
}
