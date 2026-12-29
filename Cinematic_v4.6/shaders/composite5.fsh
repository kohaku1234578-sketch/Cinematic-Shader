#version 330 compatibility
// Pass 3: volumetric clouds (depth-tested, blue-noise jittered, temporally accumulated)
//         + fog inside clouds + light shafts + rain + breath bubbles -> colortex6
//         cloud history -> colortex12, bubble depth/coverage -> colortex13 (for DoF)
#include "/lib/settings.glsl"
#include "/lib/distort.glsl"
#include "/lib/noise.glsl"

uniform sampler2D colortex6;
uniform sampler2D colortex10;
uniform sampler2D colortex12;
uniform sampler2D depthtex0;
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;
uniform sampler2D noisetex;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferPreviousProjection;
uniform mat4 gbufferPreviousModelView;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform ivec2 eyeBrightnessSmooth;
uniform int moonPhase;
uniform int worldTime;
uniform int isEyeInWater;
uniform int frameCounter;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;

#include "/lib/bluenoise.glsl"
#include "/lib/shadow.glsl"
#include "/lib/sky.glsl"
#include "/lib/lightcolor.glsl"
#include "/lib/clouds.glsl"
#include "/lib/bubbles.glsl"

in vec2 uv;

/* RENDERTARGETS: 6,12,13 */
layout(location=0) out vec4 outColor;
layout(location=1) out vec4 outCloudHistory;
layout(location=2) out vec4 outBubble;

float hgPhaseV(float c,float g){
    float g2=g*g;
    return (1.0-g2)/pow(max(1.0+g2-2.0*g*c,1e-4),1.5);
}

void main(){
    vec3 col=texture(colortex6,uv).rgb;
    float d0=texture(depthtex0,uv).r;
    float daylight=getDaylight();
    float eyeSky=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);
    vec4 vp=gbufferProjectionInverse*vec4(uv*2.0-1.0,(d0>=1.0?0.9999:d0)*2.0-1.0,1.0);
    vp.xyz/=vp.w;
    vec3 Vw=normalize(mat3(gbufferModelViewInverse)*vp.xyz);
    float sceneDist=(d0>=1.0)?1e7:length(vp.xyz);
    float mor=morningGlow();
    float eyeSkyW=smoothstep(0.30,0.75,eyeSky);           // weather only where the sky is around the player
    outCloudHistory=vec4(0.0);
    outBubble=vec4(0.0);

#ifdef VOLUMETRIC_CLOUDS
    if(isEyeInWater==0){
        float refD;
        vec4 cl=renderClouds(Vw,blueNoise(),sceneDist,refD);
        if(refD>=0.0){
  #ifdef CLOUD_TAA
            vec3 wp=cameraPosition+Vw*refD;
            vec4 pc=gbufferPreviousProjection*(gbufferPreviousModelView*vec4(wp-previousCameraPosition,1.0));
            if(pc.w>0.0){
                vec2 puv=pc.xy/pc.w*0.5+0.5;
                if(all(greaterThan(puv,vec2(0.0)))&&all(lessThan(puv,vec2(1.0)))){
                    vec4 h=texture(colortex12,puv);
                    vec4 hist=vec4(h.rgb,1.0-h.a);
                    if(!any(isnan(hist))) cl=mix(cl,hist,CLOUD_TAA_BLEND);
                }
            }
  #endif
            cl=max(cl,vec4(0.0));
            outCloudHistory=vec4(cl.rgb,1.0-cl.a);
            col=col*cl.a+cl.rgb;
        }
    }
    float camH=(cameraPosition.y-CLOUD_ALTITUDE)/cloudThickness();
    if(camH>-0.05&&camH<1.05&&CLOUD_INSIDE_FOG>0.0){
        float dc=cloudDensity(cameraPosition,true)/(0.075*CLOUD_DENSITY+1e-4);
        if(dc>0.001){
            float dist=min(sceneDist,256.0);
            float nz=0.55+0.9*fbm3(cameraPosition*0.06+Vw*min(dist,20.0)*0.06+vec3(frameTimeCounter*0.25),3);
            float fogA=1.0-exp(-dc*nz*dist*0.15*CLOUD_INSIDE_FOG);
            vec3 fc=getAmbientColor(daylight)*2.4+getDirectColor(daylight)*0.9;
            col=mix(col,fc,clamp(fogA,0.0,1.0));
        }
    }
#endif

    vec3 lightV=normalize(daylight>0.5?sunPosition:moonPosition);
    vec3 Lw=normalize(mat3(gbufferModelViewInverse)*lightV);
    vec3 lightCol=getDirectColor(daylight);

#ifdef VOLUMETRIC_LIGHT
    if(isEyeInWater==0&&eyeSky>0.01){
        float dist=min(sceneDist,shadowDistance);
        float cosT=dot(Vw,Lw);
        float phase=mix(1.0,min(hgPhaseV(cosT,0.72),8.0),0.75);
        float t=mod(float(worldTime),24000.0);
        float dm=min(abs(t-500.0),24000.0-abs(t-500.0));
        float mist=exp(-(dm/1500.0)*(dm/1500.0))*MORNING_MIST*SUNRISE_INTENSITY;
        float golden=1.0-smoothstep(0.05,0.35,Lw.y);
        float eve=eveningGlow()*SUNSET_INTENSITY;
        float sigma=0.0022*VL_STRENGTH*(1.0+golden*1.5*(1.0-0.75*mor)+eve*3.0+mist*0.35+rainStrength*eyeSkyW*1.5);
        float jit=blueNoise();
        float acc=0.0;
        float prevT=0.0;
        for(int i=0;i<VL_SAMPLES;i++){
            float f=(float(i)+jit)/float(VL_SAMPLES);
            float tt=dist*f*f;
            float dt=tt-prevT;prevT=tt;
            vec3 rel=Vw*tt;
            float vis=shadowHard(rel)*cloudShadow(rel+cameraPosition,Lw);
            acc+=vis*exp(-sigma*tt)*dt;
        }
        col+=acc*sigma*lightCol*phase*eyeSky*0.6*(1.0-0.5*mor);
    }
#endif

#ifdef SUN_SHAFTS
    if(isEyeInWater==0){
        vec4 sc=gbufferProjection*vec4(lightV,1.0);
        if(sc.w>0.0){
            vec2 sp=sc.xy/sc.w*0.5+0.5;
            float facing=max(dot(normalize(vp.xyz),lightV),0.0);
            float ang=pow(facing,5.0);
            float lightUp=smoothstep(-0.02,0.06,Lw.y);
            if(ang>0.002&&lightUp>0.0){
                vec2 delta=(sp-uv)*0.85/float(SUN_SHAFT_SAMPLES);
                float j=blueNoise();
                float acc=0.0,decay=1.0,wsum=0.0;
                for(int i=0;i<SUN_SHAFT_SAMPLES;i++){
                    vec2 st=uv+delta*(float(i)+j);
                    if(any(lessThan(st,vec2(0.0)))||any(greaterThan(st,vec2(1.0)))) break;
                    float sky=(texture(depthtex0,st).r>=1.0)?1.0:0.0;
                    float clouds=texture(colortex12,st).a;
                    acc+=sky*(1.0-clouds)*decay;
                    wsum+=decay;
                    decay*=0.96;
                }
                acc/=max(wsum,1e-3);
                float distF=(d0>=1.0)?1.0:1.0-exp(-sceneDist*0.03);
                vec3 shaftCol=(daylight>0.5)?lightCol*1.2:vec3(0.9,0.6,0.3)*0.25;
                float tod=(1.0+eveningGlow()*1.8*SUNSET_INTENSITY)*mix(1.0,(0.5+0.4*SUNRISE_INTENSITY)*((d0>=1.0)?1.0:0.4),mor);
                col+=shaftCol*acc*ang*distF*lightUp*SUN_SHAFT_STRENGTH*0.6*tod*mix(0.3,1.0,eyeSky)*smoothstep(0.05,0.40,eyeSky)*(1.0-rainStrength*0.7);
            }
        }
    }
#endif

    vec4 w=texture(colortex10,uv);
    if(w.a>0.001){
        bool snow=w.r>=0.5;
        float inten=snow?(w.r-0.5)*2.0:w.r*2.0;
        float bl=w.g,sl=w.b;
        vec3 amb=getAmbientColor(daylight)*sl*sl;
        vec3 sun=getDirectColor(daylight)*sl;
        vec3 torch=kelvinRGB(float(BLOCKLIGHT_TEMP))*blockLightCurve(bl);
        if(snow){
            col=col*(1.0-w.a)+w.a*inten*(amb*2.2+sun*0.5+torch);
        }else{
            vec3 bg=texture(colortex6,clamp(uv+vec2(0.0025,0.0),vec2(0.001),vec2(0.999))).rgb;
            float fwd=pow(max(dot(Vw,Lw),0.0),6.0);
            vec3 hl=amb*1.6+sun*(0.08+0.6*fwd)+torch*1.2;
            vec3 drop=bg*0.85+hl*(0.35+0.65*inten);
            col=mix(col,drop,w.a);
        }
    }

    if(isEyeInWater==1){
        vec2 off;float rim,spec,cover,bdepth;
        bubbles(uv,off,rim,spec,cover,bdepth);
        if(cover>0.0){
            vec3 b=texture(colortex6,clamp(uv+off,vec2(0.001),vec2(0.999))).rgb;
            vec3 env=texture(colortex6,clamp(uv+vec2(0.0,0.08),vec2(0.001),vec2(0.999))).rgb;
            b=mix(b,b*1.05+env*0.6+vec3(0.04,0.06,0.07),rim);
            b+=vec3(1.0)*spec*0.9;
            col=mix(col,b,clamp(cover*4.0,0.0,1.0));
            outBubble=vec4(bdepth,cover,0.0,0.0);
        }
    }

    if(any(isnan(col))||any(isinf(col))) col=vec3(0.0);
    outColor=vec4(max(col,vec3(0.0)),1.0);
}
