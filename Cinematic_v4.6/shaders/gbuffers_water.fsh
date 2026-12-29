#version 330 compatibility
#include "/lib/settings.glsl"
#include "/lib/noise.glsl"
#include "/lib/water.glsl"
#include "/lib/encode.glsl"

uniform sampler2D gtexture;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

in vec2 uv;
in vec2 lm;
in vec4 tint;
in vec3 normalEye;
in vec3 normalWorld;
in vec3 worldPos;
in vec2 texMid;
in vec2 texHalf;
flat in int isWater;
flat in int blockId;

// colortex4 (no blending): xy = octahedral world normal, z = block light, w = 0.2+0.8*sky light (>0.1 = surface)
// colortex5 (no blending): rgb = sqrt(transmission filter) / water texture, a = kind/4
/* RENDERTARGETS: 0,2,4,5 */
layout(location=0) out vec4 color;
layout(location=1) out vec4 normalData;
layout(location=2) out vec4 waterData;
layout(location=3) out vec4 waterTex;

void main(){
    vec2 l=clamp((lm-0.03125)*1.06667,0.0,1.0);
    if(isWater==1){
        vec3 nG=normalize(normalWorld);
        if(!gl_FrontFacing) nG=-nG;
        vec3 n;
        if(abs(nG.y)>0.5){
            float dist=length(worldPos-cameraPosition);
            float detail=1.0-smoothstep(16.0,96.0,dist);
            n=waterNormal(worldPos.xz,frameTimeCounter*WAVE_SPEED,max(detail,0.15));
        }else{
            n=nG;
        }
        vec4 t=texture(gtexture,uv)*tint;
        color=vec4(0.0);
        normalData=vec4(0.0);
        waterData=vec4(octEncode(n),l.x,0.2+0.8*l.y);
        waterTex=vec4(t.rgb,1.0);
    }else if(blockId==10010||blockId==10011||blockId==10012){
        // glass / stained glass / ice: shaded physically in composite2
        vec3 nG=normalize(normalWorld);
        if(!gl_FrontFacing) nG=-nG;
        vec2 local=(uv-(texMid-texHalf))/max(2.0*texHalf,vec2(1e-6));
        bool border=any(lessThan(local,vec2(1.0/16.0)))||any(greaterThan(local,vec2(15.0/16.0)));
        vec4 a=texture(gtexture,border?texMid:uv)*tint;
        vec3 filt;
        float kind;
        if(blockId==10010){
            float streak=border?0.0:a.a;
            filt=vec3(0.96)-streak*0.10;
            kind=1.0;
        }else if(blockId==10011){
            vec3 tl=pow(a.rgb,vec3(2.2));
            tl/=max(max(tl.r,max(tl.g,tl.b)),1e-3);
            filt=mix(vec3(1.0),tl,clamp(a.a*1.1,0.0,1.0))*mix(1.0,0.75,a.a);
            kind=2.0;
        }else{
            vec3 tl=pow(a.rgb,vec3(2.2));
            tl/=max(max(tl.r,max(tl.g,tl.b)),1e-3);
            filt=mix(vec3(1.0),tl,0.30);
            kind=3.0;
        }
        color=vec4(0.0);
        normalData=vec4(0.0);
        waterData=vec4(octEncode(nG),l.x,0.2+0.8*l.y);
        waterTex=vec4(sqrt(clamp(filt,0.0,1.0)),kind/4.0);
    }else{
        vec4 a=texture(gtexture,uv)*tint;
        if(a.a<0.1) discard;
        color=a;
        normalData=vec4(0.0);          // keep the normals of the surface behind (data buffer, no blending)
        waterData=vec4(0.0);
        waterTex=vec4(0.0);
    }
}
