#version 330 compatibility
// Pass 6: eye adaptation. colortex15 (never cleared): r = adapted exposure, g = log2 metered luminance.
#include "/lib/settings.glsl"

uniform sampler2D colortex6;
uniform sampler2D colortex15;
uniform ivec2 eyeBrightnessSmooth;
uniform int isEyeInWater;
uniform float frameTime;

const bool colortex6MipmapEnabled = true;

in vec2 uv;

/* RENDERTARGETS: 15 */
layout(location=0) out vec4 outExposure;

float luma(vec3 c){return dot(c,vec3(0.2126,0.7152,0.0722));}

void main(){
    float sum=0.0,wsum=0.0;
    for(int y=0;y<6;y++){
        for(int x=0;x<8;x++){
            vec2 t=(vec2(float(x),float(y))+0.5)/vec2(8.0,6.0);
            vec2 c=(t-0.5)*vec2(1.6,1.2);
            float w=exp(-dot(c,c)*2.5);
            float l=luma(textureLod(colortex6,t,5.0).rgb);
            if(isnan(l)||isinf(l)) l=0.0;
            sum+=log2(max(l,1e-4))*w;
            wsum+=w;
        }
    }
    float logAvg=sum/max(wsum,1e-4);
    float avg=exp2(logAvg);
    float sky=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
    float key=mix(0.34,0.25,sky);
    float target=pow(key/max(avg,1e-4),ADAPTATION_STRENGTH);
    target=clamp(target,0.30,mix(5.0,1.5,sky));
    if(isEyeInWater==1) target=clamp(target,0.6,2.5);
    vec4 prev=texture(colortex15,vec2(0.5));
    float cur=target;
#ifdef EYE_ADAPTATION
    if(prev.b>0.5&&!isnan(prev.r)&&!isinf(prev.r)&&prev.r>0.0){
        float rate=(target<prev.r)?2.2:0.45;
        float k=1.0-exp(-max(frameTime,0.0)*rate*ADAPTATION_SPEED);
        cur=exp2(mix(log2(prev.r),log2(target),clamp(k,0.0,1.0)));
    }
#else
    cur=1.0;
#endif
    // a = current target: final.fsh derives the glare from cur/target (zero once adapted)
    outExposure=vec4(cur,logAvg,1.0,target);
}
