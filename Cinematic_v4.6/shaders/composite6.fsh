#version 330 compatibility
// Pass 4: wide-angle depth of field (thin lens, round bokeh). Almost pan-focus; only things very
// close to the lens (and close breath bubbles, colortex13) blur. Focus = screen centre.
#include "/lib/settings.glsl"
#include "/lib/noise.glsl"

uniform sampler2D colortex1;
uniform sampler2D colortex6;
uniform sampler2D colortex13;
uniform sampler2D depthtex0;
uniform float centerDepthSmooth;
uniform float near;
uniform float far;
uniform float viewWidth;
uniform float viewHeight;

const float centerDepthHalflife = 1.2;
const bool colortex6MipmapEnabled = true;

in vec2 uv;

/* RENDERTARGETS: 6 */
layout(location=0) out vec4 outColor;

float linearZ(float d){
    return 2.0*near*far/(far+near-(d*2.0-1.0)*(far-near));
}
float sceneZ(vec2 t){
    vec2 b=texture(colortex13,t).rg;
    if(b.g>0.25) return max(b.r,0.05);
    return linearZ(texture(depthtex0,t).r);
}
bool handAt(vec2 t){return int(texture(colortex1,t).b*255.0+0.5)==5&&texture(colortex13,t).g<0.25;}
float maxBlur(){return DOF_MAX_BLUR*viewHeight/1080.0;}
float cocPx(float z,float focus){
    float f=float(DOF_FOCAL_LENGTH)*0.001;
    float c=f*f/(DOF_FSTOP*max(focus-f,0.01))*abs(z-focus)/max(z,0.01);
    float px=c/0.024*viewHeight*DOF_STRENGTH;
    return min(max(px-0.5,0.0),maxBlur());
}
float luma(vec3 c){return dot(c,vec3(0.2126,0.7152,0.0722));}

void main(){
    vec3 col=texture(colortex6,uv).rgb;
#ifdef DOF
    float focus=max(linearZ(centerDepthSmooth),0.3);
    float zc=sceneZ(uv);
    float cc=handAt(uv)?0.0:cocPx(zc,focus);
    vec2 pixel=1.0/vec2(viewWidth,viewHeight);
    float rot=ign(gl_FragCoord.xy)*6.2831853;
    float R=cc;
    for(int k=0;k<8;k++){
        float a=rot+float(k)*0.7853982;
        for(int s=1;s<=2;s++){
            float rr=maxBlur()*float(s)*0.5;
            vec2 st=clamp(uv+vec2(cos(a),sin(a))*rr*pixel,vec2(0.001),vec2(0.999));
            float zs=sceneZ(st);
            if(zs<zc&&!handAt(st)){
                float cs=cocPx(zs,focus);
                if(cs>rr) R=max(R,cs);
            }
        }
    }
    if(R>0.6){
        float lod=clamp(log2(R*1.8/sqrt(float(DOF_SAMPLES))),0.0,1.0);   // v4.1: no coarse mips across depth edges
        vec3 sum=col;
        float wsum=1.0;
        for(int i=0;i<DOF_SAMPLES;i++){
            float a=rot+float(i)*2.39996323;
            float r=sqrt((float(i)+0.5)/float(DOF_SAMPLES))*R;
            vec2 st=clamp(uv+vec2(cos(a),sin(a))*r*pixel,vec2(0.001),vec2(0.999));
            vec3 s=textureLod(colortex6,st,lod).rgb;
            float zs=sceneZ(st);
            float cs=handAt(st)?0.0:cocPx(zs,focus);
            float reach=(zs<zc-0.05)?cs:min(cs,cc);
            float w=smoothstep(r-1.0,r+0.5,reach);
            // depth-aware: a sample much deeper than this pixel may not leak in unless this pixel
            // itself is strongly blurred (sharp near wall stays free of the bright background)
            float dz=(zs-zc)/max(zc,0.1);
            if(dz>0.25&&cc<2.0) w=0.0;
            w*=1.0+2.0*smoothstep(1.5,6.0,luma(s));
            sum+=s*w;
            wsum+=w;
        }
        col=sum/wsum;
    }
#endif
    outColor=vec4(col,1.0);
}
