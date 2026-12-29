#version 330 compatibility
// Pass 1: screen-space global illumination (one diffuse bounce + colour bleeding).
#include "/lib/settings.glsl"
#include "/lib/noise.glsl"
#include "/lib/encode.glsl"

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform float viewWidth;
uniform float viewHeight;

const bool colortex3MipmapEnabled = true;

in vec2 uv;

/* RENDERTARGETS: 3 */
layout(location=0) out vec4 outColor;

vec3 reconstruct(vec2 t,float depth){
    vec4 v=gbufferProjectionInverse*vec4(vec3(t,depth)*2.0-1.0,1.0);
    return v.xyz/v.w;
}

void main(){
    vec3 c=textureLod(colortex3,uv,0.0).rgb;
#ifdef SSGI
    float d0=texture(depthtex0,uv).r,d1=texture(depthtex1,uv).r;
    bool transPix=texture(colortex4,uv).a>0.1&&d0<d1;
    float d=transPix?d1:d0;
    vec4 lmd=texture(colortex1,uv);
    int mat=int(lmd.b*255.0+0.5);
    if(d<1.0&&mat!=5&&lmd.b>0.0){
        vec3 p=reconstruct(uv,d);
        vec3 n=gbGeoNormal(texture(colortex2,uv));
        vec3 albedo=pow(texture(colortex0,uv).rgb,vec3(2.2));
        float dist=length(p);
        float pxPerBlock=gbufferProjection[1][1]*viewHeight*0.5/max(dist,0.05);
        float radiusPx=clamp(SSGI_RADIUS*pxPerBlock,4.0,160.0);
        // v4.1: mip level capped at 1. Coarse mips (up to lod 4 = 16x16 px blocks) averaged the
        // bright far side of an opening together with the near wall -> square ghost patches.
        float lod=clamp(log2(radiusPx/24.0),0.0,1.0);
        vec2 pixel=1.0/vec2(viewWidth,viewHeight);
        float rot=ign(gl_FragCoord.xy)*6.2831853;
        vec3 gi=vec3(0.0);
        for(int i=0;i<SSGI_SAMPLES;i++){
            float a=rot+float(i)*2.39996323;
            float r=sqrt((float(i)+0.5)/float(SSGI_SAMPLES))*radiusPx;
            vec2 st=uv+vec2(cos(a),sin(a))*r*pixel;
            if(any(lessThan(st,vec2(0.002)))||any(greaterThan(st,vec2(0.998)))) continue;
            float sd=texture(depthtex1,st).r;
            if(sd>=1.0) continue;
            if(int(texture(colortex1,st).b*255.0+0.5)==10) continue;   // doors / trapdoors do not bounce light
            vec3 ps=reconstruct(st,sd);
            vec3 v=ps-p;
            float l=length(v);
            if(l<0.05) continue;
            // depth-aware: surfaces much further away than the GI radius (the far side of a hole)
            // get weight 0 instead of bleeding their colour onto this wall
            if(l>SSGI_RADIUS*2.0) continue;
            if(abs(ps.z-p.z)>SSGI_RADIUS*1.5) continue;
            vec3 dir=v/l;
            float cosR=max(dot(n,dir),0.0);
            vec3 ns=gbGeoNormal(texture(colortex2,st));
            float cosS=max(dot(ns,-dir),0.0);
            float fall=1.0/(1.0+l*l/(SSGI_RADIUS*SSGI_RADIUS)*3.0);
            vec3 Ls=textureLod(colortex3,st,lod).rgb;
            gi+=Ls*cosR*(0.25+0.75*cosS)*fall;
        }
        gi*=2.0*SSGI_STRENGTH/float(SSGI_SAMPLES);
        float fade=1.0-smoothstep(48.0,96.0,dist);
        c+=albedo*gi*fade*0.5;
    }
#endif
    if(any(isnan(c))||any(isinf(c))) c=vec3(0.0);
    outColor=vec4(max(c,vec3(0.0)),1.0);
}
