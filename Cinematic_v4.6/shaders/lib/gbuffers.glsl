#ifndef CINE_GBUFFERS_GLSL
#define CINE_GBUFFERS_GLSL
// Shared G-buffer program for opaque / cutout geometry.
// The including file defines exactly one of
//     GB_TERRAIN  GB_BLOCK  GB_ENTITIES  GB_HAND  GB_PARTICLES  GB_BASIC
// and exactly one of VSH / FSH. RENDERTARGETS (in each .fsh) is always  0,1,2,7 :
//   colortex0  albedo (sRGB)
//   colortex1  r = block light, g = sky light, b = material ID / 255, a = texture AO
//   colortex2  rg = detail normal, ba = geometric normal (octahedral, lib/encode.glsl)
//   colortex7  LabPBR specular map (r smoothness, g F0/metal, b porosity/SSS, a emission)
// v3.4: no screen-space derivatives of positions or light maps are used for lighting any more.
// dFdx/dFdy of a linearly interpolated value are constant per TRIANGLE, so anything derived from
// them (light direction, flat normals) changes abruptly along the quad diagonal -> triangle shadows.
// Lighting now uses only the smooth vertex normal (and normal maps) and the per-pixel light map.

#define MAT_GENERIC 1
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

#if defined(GB_TERRAIN)||defined(GB_BLOCK)||defined(GB_ENTITIES)||defined(GB_HAND)
    #define GB_PBR
#endif
// v3.7: parallax displacement (POM) removed completely.
// Procedural normal relief from the texture brightness, blocks and mobs only (never the hand).
#if NORMAL_STRENGTH>0&&(defined(GB_TERRAIN)||defined(GB_ENTITIES))
    #define GB_BUMP
#endif

#include "/lib/encode.glsl"

// =====================================================================================
#ifdef VSH
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;

#include "/lib/waving.glsl"

#ifdef GB_TERRAIN
in vec4 mc_Entity;
in vec2 mc_midTexCoord;
#endif
#ifdef GB_PBR
in vec4 at_tangent;
#endif

out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 normalV;
out vec3 viewPos;
#ifdef GB_PBR
out vec3 tangentV;
out vec3 binormalV;
#endif
#ifdef GB_TERRAIN
out vec2 texMid;
out vec2 texHalf;
#endif
flat out int matID;
flat out vec4 matSpec;   // built-in material (LabPBR encoding) for blocks without a _s map

void main(){
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    lm=clamp(((gl_TextureMatrix[1]*gl_MultiTexCoord1).xy-0.03125)*1.06667,0.0,1.0);
    tint=gl_Color;
    normalV=normalize(gl_NormalMatrix*gl_Normal);
    vec4 vp=gl_ModelViewMatrix*gl_Vertex;
    matSpec=vec4(0.0);

#if defined(GB_ENTITIES)
    matID=MAT_ENTITY;
#elif defined(GB_HAND)
    matID=MAT_HAND;
#else
    matID=MAT_GENERIC;
#endif

#ifdef GB_TERRAIN
    texMid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0.0,1.0)).xy;
    texHalf=abs(uv-texMid);
    int id=int(mc_Entity.x+0.5);
    int waveType=waveTypeFromID(id);
    if(waveType==1||waveType==4) matID=MAT_LEAVES;
    if(waveType==2||waveType==3) matID=MAT_PLANT;
    if(id==10007) matID=MAT_EMISSIVE;
    if(id==10050) matID=MAT_LIGHTSRC;                              // point / area light sources (flag for light extraction)
    if(id==10008) matID=MAT_LAVA;
    if(id==10021||id==10022) matID=MAT_DOOR;
    if(id==10023) matID=MAT_ORE;                                   // ores: crystal / metal pixels glow faintly                       // doors / trapdoors: no glow, no SSS, no bump
    // built-in materials (r smoothness, g F0 or LabPBR metal code, b SSS, a emission); F0=((n-1)/(n+1))^2
    if(id==10013){matID=MAT_ICE;      matSpec=vec4(0.85,0.018,200.0/255.0,0.0);}  // packed / blue ice
  #ifdef MATERIAL_REFLECTIONS
    if(id==10014){matID=MAT_POLISHED; matSpec=vec4(0.93,0.060,0.0,0.0);}          // polished stone
    if(id==10015){matID=MAT_POLISHED; matSpec=vec4(0.97,0.172,0.0,0.0);}          // diamond
    if(id==10020){matID=MAT_POLISHED; matSpec=vec4(0.96,0.051,0.0,0.0);}          // emerald
    if(id==10016){matID=MAT_POLISHED; matSpec=vec4(0.88,230.0/255.0,0.0,0.0);}    // iron
    if(id==10017){matID=MAT_POLISHED; matSpec=vec4(0.92,231.0/255.0,0.0,0.0);}    // gold
    if(id==10018){matID=MAT_POLISHED; matSpec=vec4(0.85,234.0/255.0,0.0,0.0);}    // copper
    if(id==10019){matID=MAT_POLISHED; matSpec=vec4(0.80,1.0,0.0,0.0);}            // netherite
  #endif
  #ifdef WAVING_PLANTS
    if(waveType>0){
        vec3 rel=(gbufferModelViewInverse*vp).xyz;
        bool top=uv.y<texMid.y;
        rel+=wavingOffset(rel+cameraPosition,waveType,top);
        vp=gbufferModelView*vec4(rel,1.0);
    }
  #endif
#endif

    viewPos=vp.xyz;
#ifdef GB_PBR
    vec3 t=gl_NormalMatrix*at_tangent.xyz;
    tangentV=(dot(t,t)>1e-8)?normalize(t):vec3(0.0);
    binormalV=cross(tangentV,normalV)*(at_tangent.w<0.0?-1.0:1.0);
#endif
    gl_Position=gl_ProjectionMatrix*vp;
}
#endif

// =====================================================================================
#ifdef FSH
uniform sampler2D gtexture;
#ifdef GB_PBR
uniform sampler2D normals;
uniform sampler2D specular;
#endif
#ifdef GB_ENTITIES
uniform vec4 entityColor;
#endif

in vec2 uv;
in vec2 lm;
in vec4 tint;
in vec3 normalV;
in vec3 viewPos;
#ifdef GB_PBR
in vec3 tangentV;
in vec3 binormalV;
#endif
#ifdef GB_TERRAIN
in vec2 texMid;
in vec2 texHalf;
#endif
flat in int matID;
flat in vec4 matSpec;

layout(location=0) out vec4 outAlbedo;
layout(location=1) out vec4 outLight;
layout(location=2) out vec4 outNormal;
layout(location=3) out vec4 outSpecular;

float lumaOf(vec3 c){return dot(c,vec3(0.2126,0.7152,0.0722));}

void main(){
    vec2 dx=dFdx(uv),dy=dFdy(uv);        // texture LOD only (never used for lighting)
    vec3 N=normalize(normalV);            // smooth vertex normal
    float tAO=1.0;

#ifdef GB_BASIC
    vec4 albedo=tint;
#else
    vec4 albedo=textureGrad(gtexture,uv,dx,dy)*tint;
#endif
    if(albedo.a<0.1) discard;
#ifdef GB_ENTITIES
    albedo.rgb=mix(albedo.rgb,entityColor.rgb,entityColor.a);
#endif

    vec4 spec=vec4(0.0);
#ifdef GB_PBR
    bool hasTangent=dot(tangentV,tangentV)>0.5;
    bool normalMapped=false;
  #ifdef LABPBR
    if(hasTangent){
        vec4 nm=textureGrad(normals,uv,dx,dy);
        if(!all(lessThan(abs(nm-vec4(0.5,0.5,1.0,1.0)),vec4(0.02)))){
            vec2 xy=nm.xy*2.0-1.0;
            vec3 nt=vec3(xy,sqrt(max(1.0-dot(xy,xy),0.0)));
            N=normalize(mat3(normalize(tangentV),normalize(binormalV),N)*nt);
            tAO*=nm.b;
            normalMapped=true;
        }
    }
    spec=textureGrad(specular,uv,dx,dy);
  #endif
    if(dot(spec,spec)<1e-6) spec=matSpec;
#endif

#ifdef GB_BUMP
    // ---- procedural normal relief (4 levels) ----
    // Height = texture brightness; slopes from the neighbouring texels in texture space with the
    // smooth tangent frame (no per-triangle derivatives). For blocks every lookup is clamped half
    // a texel INSIDE the block's own atlas tile, so nothing is read from the neighbouring sprite
    // -> no lines along block edges. Sampled at mip 0 (no mip bleeding between sprites).
    bool flatMat=(matID==MAT_POLISHED||matID==MAT_ICE||matID==MAT_EMISSIVE||matID==MAT_LIGHTSRC||matID==MAT_LAVA||matID==MAT_DOOR);
    const float bumpLevel[5]=float[5](0.0,1.0,2.0,3.2,4.8);
    float bumpS=bumpLevel[NORMAL_STRENGTH]*(1.0-smoothstep(20.0,56.0,length(viewPos)));
    if(hasTangent&&!flatMat&&!normalMapped&&bumpS>0.001){
        vec2 texel=1.0/vec2(textureSize(gtexture,0));
  #ifdef GB_TERRAIN
        // texHalf is never larger than the real half size of the sprite, so these bounds are
        // always inside it (for partial faces like slabs they are just a little tighter)
        vec2 tMin=texMid-texHalf+texel*0.5;
        vec2 tMax=max(tMin,texMid+texHalf-texel*0.5);
        #define BUMP_AT(o) lumaOf(textureLod(gtexture,clamp(uv+(o),tMin,tMax),0.0).rgb)
  #else
        #define BUMP_AT(o) lumaOf(textureLod(gtexture,uv+(o),0.0).rgb)
  #endif
        float hL=BUMP_AT(vec2(-texel.x,0.0)),hR=BUMP_AT(vec2(texel.x,0.0));
        float hD=BUMP_AT(vec2(0.0,-texel.y)),hU=BUMP_AT(vec2(0.0,texel.y));
        float hC=BUMP_AT(vec2(0.0));
        vec3 bn=normalize(vec3(-(hR-hL)*bumpS,-(hU-hD)*bumpS,1.0));
        N=normalize(mat3(normalize(tangentV),normalize(binormalV),N)*bn);
        // dark texels (gaps between cobblestones, mortar) become small crevices for the micro shadows
        float hN=0.25*(hL+hR+hD+hU);
        tAO*=clamp(1.0-max(hN-hC,0.0)*0.9*bumpS,0.45,1.0);
    }
#endif

#ifdef GB_TERRAIN
  #ifdef ORE_GLOW
    // ---- ores: only the crystal / metal pixels glow ----
    // Compared with the average colour of the tile (= mostly the host stone), a pixel glows when
    // its chroma differs (diamond, emerald, gold, redstone, lapis, copper ...) or when it is much
    // brighter (quartz on netherrack, iron). Grey stone / deepslate and netherrack stay dark.
    if(matID==MAT_ORE){
        vec3 avg=textureLod(gtexture,texMid,8.0).rgb;
        vec3 c=albedo.rgb;
        float lc=lumaOf(c),la=lumaOf(avg);
        float chromaDiff=length((c-lc)-(avg-la));
        float lift=max(lc-la-0.12,0.0);
        float oreMask=smoothstep(0.07,0.20,chromaDiff+lift*0.8);
        spec.a=max(spec.a,oreMask*0.16*ORE_GLOW_STRENGTH);
    }
  #endif
#endif

    outAlbedo=albedo;
    outLight=vec4(lm,float(matID)/255.0,tAO);
#if defined(GB_PARTICLES)||defined(GB_BASIC)
    outNormal=gbEncodeNormals(vec3(0.0,0.0,1.0),vec3(0.0,0.0,1.0));   // camera-facing
#else
    outNormal=gbEncodeNormals(N,normalize(normalV));
#endif
    outSpecular=spec;
}
#endif
#endif
