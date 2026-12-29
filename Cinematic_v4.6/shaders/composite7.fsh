#version 330 compatibility
// Pass 5: camera motion blur (rotation + movement).
#include "/lib/settings.glsl"
#include "/lib/noise.glsl"

uniform sampler2D colortex1;
uniform sampler2D colortex6;
uniform sampler2D depthtex0;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferPreviousProjection;
uniform mat4 gbufferPreviousModelView;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;

in vec2 uv;

/* RENDERTARGETS: 6 */
layout(location=0) out vec4 outColor;

void main(){
    vec3 col=texture(colortex6,uv).rgb;
#ifdef MOTION_BLUR
    bool hand=int(texture(colortex1,uv).b*255.0+0.5)==5;
    if(!hand){
        float d=texture(depthtex0,uv).r;
        vec4 vp=gbufferProjectionInverse*vec4(vec3(uv,d)*2.0-1.0,1.0);
        vp/=vp.w;
        float zc=-vp.z;
        vec3 wp=(gbufferModelViewInverse*vp).xyz+cameraPosition;
        vec4 prev=gbufferPreviousProjection*(gbufferPreviousModelView*vec4(wp-previousCameraPosition,1.0));
        vec2 prevUV=(prev.w>0.0)?prev.xy/prev.w*0.5+0.5:uv;
        vec2 vel=(uv-prevUV)*MOTION_BLUR_STRENGTH;
        float len=length(vel);
        if(len>0.045) vel*=0.045/len;
        if(len>0.0005){
            float jit=ign(gl_FragCoord.xy);
            vec3 sum=vec3(0.0);
            float wsum=0.0;
            for(int i=0;i<MOTION_BLUR_SAMPLES;i++){
                float f=(float(i)+jit)/float(MOTION_BLUR_SAMPLES)-0.5;
                vec2 st=clamp(uv+vel*f,vec2(0.001),vec2(0.999));
                if(int(texture(colortex1,st).b*255.0+0.5)==5) continue;
                // v4.1 depth-aware: samples on another surface (depth jump) are excluded
                vec4 vs=gbufferProjectionInverse*vec4(vec3(st,texture(depthtex0,st).r)*2.0-1.0,1.0);
                float zs=-vs.z/vs.w;
                float w=1.0-smoothstep(0.08,0.20,abs(zs-zc)/max(zc,0.1));
                if(w<=0.0) continue;
                sum+=texture(colortex6,st).rgb*w;
                wsum+=w;
            }
            if(wsum>0.0) col=sum/wsum;
        }
    }
#endif
    outColor=vec4(col,1.0);
}
