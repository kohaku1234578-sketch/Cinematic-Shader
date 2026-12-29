#version 330 compatibility
// Pass 2: translucent surfaces and reflections -> colortex6
//   water from above / below, glass / stained glass / ice, puddles & polished blocks,
//   underwater fog + curtains of light falling from the whole surface
#include "/lib/settings.glsl"
#include "/lib/distort.glsl"
#include "/lib/noise.glsl"
#include "/lib/encode.glsl"

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D colortex8;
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
uniform ivec2 eyeBrightnessSmooth;
uniform int moonPhase;
uniform int worldTime;
uniform int isEyeInWater;
uniform float rainStrength;
uniform float frameTimeCounter;
uniform float viewWidth;
uniform float viewHeight;
uniform float near;
uniform float far;

#include "/lib/water.glsl"
#include "/lib/shadow.glsl"
#include "/lib/sky.glsl"
#include "/lib/lightcolor.glsl"
#include "/lib/clouds.glsl"

const bool colortex3MipmapEnabled = true;

in vec2 uv;

/* RENDERTARGETS: 6 */
layout(location=0) out vec4 outColor;

vec3 viewPosAt(vec2 t,float depth){
    vec4 v=gbufferProjectionInverse*vec4(vec3(t,depth)*2.0-1.0,1.0);
    return v.xyz/v.w;
}
vec3 toScreen(vec3 v){
    vec4 c=gbufferProjection*vec4(v,1.0);
    return c.xyz/c.w*0.5+0.5;
}
bool onScreen(vec2 t){
    return all(greaterThan(t,vec2(0.001)))&&all(lessThan(t,vec2(0.999)));
}
vec3 safe3(vec3 x){
    if(any(isnan(x))||any(isinf(x))) return vec3(0.0);
    return clamp(x,vec3(0.0),vec3(60000.0));
}
// 1 in the middle of the screen, 0 at the borders: refraction offsets never run off-screen.
float screenEdgeFade(vec2 t){
    vec2 e=smoothstep(vec2(0.0),vec2(0.08),t)*(1.0-smoothstep(vec2(0.92),vec2(1.0),t));
    return e.x*e.y;
}
float schlick(float cosT,float f0){
    return f0+(1.0-f0)*pow(clamp(1.0-cosT,0.0,1.0),5.0);
}
float fresnelDielectric(float cosI,float eta){
    cosI=clamp(cosI,0.0,1.0);
    float sinT2=eta*eta*(1.0-cosI*cosI);
    if(sinT2>=1.0) return 1.0;
    float cosT=sqrt(max(1.0-sinT2,0.0));
    float rs=(eta*cosI-cosT)/max(eta*cosI+cosT,1e-5);
    float rp=(cosI-eta*cosT)/max(cosI+eta*cosT,1e-5);
    return clamp(0.5*(rs*rs+rp*rp),0.0,1.0);
}
bool isWaterAt(vec2 t){
    return texture(colortex4,t).a>0.1&&texture(depthtex0,t).r<texture(depthtex1,t).r;
}
bool traceSSR(vec3 origin,vec3 dir,out vec2 hitUV,out float fade){
    hitUV=vec2(0.0);fade=0.0;
#ifdef WATER_SSR
    float stepLen=0.35+0.02*length(origin);
    vec3 p=origin+dir*0.05;
    vec3 prev=p;
    float jitter=ign(gl_FragCoord.xy);
    for(int i=0;i<SSR_STEPS;i++){
        prev=p;
        p+=dir*stepLen*(i==0?jitter+0.5:1.0);
        stepLen*=1.18;
        if(p.z>-near) return false;
        vec3 s=toScreen(p);
        if(any(lessThan(s.xy,vec2(0.0)))||any(greaterThan(s.xy,vec2(1.0)))) return false;
        float sd=texture(depthtex1,s.xy).r;
        if(sd>=1.0) continue;
        float sceneZ=viewPosAt(s.xy,sd).z;
        float diff=sceneZ-p.z;
        float thick=max(stepLen*1.5,0.5);
        if(diff>0.0&&diff<thick){
            vec3 a=prev,b=p;
            for(int j=0;j<SSR_REFINE;j++){
                vec3 m=(a+b)*0.5;
                vec3 sm=toScreen(m);
                float z=viewPosAt(sm.xy,texture(depthtex1,sm.xy).r).z;
                if(z-m.z>0.0) b=m; else a=m;
            }
            vec3 sh=toScreen(b);
            hitUV=sh.xy;
            if(!onScreen(hitUV)||isWaterAt(hitUV)) return false;
            vec2 edge=smoothstep(vec2(0.0),vec2(0.08),sh.xy)*(1.0-smoothstep(vec2(0.92),vec2(1.0),sh.xy));
            fade=edge.x*edge.y*(1.0-float(i)/float(SSR_STEPS));
            if(isnan(fade)) fade=0.0;
            return true;
        }
    }
#endif
    return false;
}
float ggxSpec(vec3 N,vec3 V,vec3 L,float a){
    vec3 H=normalize(L+V);
    float NdH=max(dot(N,H),0.0);
    float NdL=max(dot(N,L),0.0);
    float NdV=max(dot(N,V),1e-3);
    float a2=a*a;
    float dd=NdH*NdH*(a2-1.0)+1.0;
    float D=a2/(3.14159265*dd*dd);
    float k=a*0.5;
    float G=(NdL/(NdL*(1.0-k)+k))*(NdV/(NdV*(1.0-k)+k));
    float F=schlick(max(dot(H,V),0.0),0.02);
    return D*G*F/(4.0*NdV*max(NdL,1e-3))*NdL;
}
float hgPhase(float c,float g){
    float g2=g*g;
    return (1.0-g2)/(12.5663706*pow(max(1.0+g2-2.0*g*c,1e-4),1.5));
}
// Curtains of light under water: several layers of thin, wandering sheets.
float lightCurtains(vec2 q,float t){
    float w=GODRAY_WIDTH;
    float sum=0.0;
    for(int i=0;i<3;i++){
        float fi=float(i);
        float a=fi*2.1+0.4;
        vec2 dA=vec2(cos(a),sin(a));
        vec2 dB=vec2(-dA.y,dA.x);
        float along=dot(q,dB)*(0.05+0.03*fi)/w;
        float across=dot(q,dA)*(0.55+0.35*fi)/w;
        float warp=vnoise(vec2(along*2.0+t*0.06,fi*7.1))*2.5*GODRAY_SHIMMER;
        float n=vnoise(vec2(across+warp+t*(0.10+0.05*fi)*GODRAY_SHIMMER,along+fi*13.7));
        sum+=pow(smoothstep(0.45,1.0,n),2.0)*(1.0-fi*0.25);
    }
    float swell=0.55+0.45*vnoise(q*0.04/w+vec2(t*0.02,-t*0.015));
    return clamp(sum*swell,0.0,2.0);
}
vec3 reflectScene(vec3 p,vec3 R,vec3 skyRefl,float allow){
    vec3 refl=safe3(skyRefl);
    vec2 hitUV;float hitFade;
    if(allow>0.0&&traceSSR(p,R,hitUV,hitFade)){
        vec3 hitCol=safe3(texture(colortex3,hitUV).rgb);
        float f=clamp(hitFade*allow,0.0,1.0);
        if(isnan(f)) f=0.0;
        refl=mix(refl,hitCol,f);
    }
    return safe3(refl);
}

void main(){
    vec3 base=texture(colortex3,uv).rgb;
    vec3 col=base;
    float d0=texture(depthtex0,uv).r;
    float d1=texture(depthtex1,uv).r;
    vec4 wData=texture(colortex4,uv);
    vec4 tData=texture(colortex5,uv);
    int kind=int(tData.a*4.0+0.5);
    bool transPix=wData.a>0.1&&d0<d1;
    bool waterPix=transPix&&kind==KIND_WATER;
    bool eyeInWater=(isEyeInWater==1);

    float daylight=getDaylight();
    vec3 lightDirV=normalize(daylight>0.5?sunPosition:moonPosition);
    vec3 direct=getDirectColor(daylight);
    vec3 ambient=getAmbientColor(daylight);
    vec3 sigA=waterAbsorb();
    vec3 sigS=waterScatter();
    vec3 sigE=sigA+sigS;
    vec3 sigSf=sigS+waterTurbidity();
    vec3 sigEf=(sigA+sigSf)*UNDERWATER_FOG_DENSITY;
    float eyeSky=clamp(float(eyeBrightnessSmooth.y)/240.0,0.0,1.0);

    if(waterPix){
        vec3 pS=viewPosAt(uv,d0);
        vec3 V=normalize(pS);
        vec3 Nw=octDecode(wData.xy);
        vec3 Nv=normalize(mat3(gbufferModelView)*Nw);
        vec3 upV=mat3(gbufferModelView)*vec3(0.0,1.0,0.0);
        float skyLM=clamp((wData.a-0.2)/0.8,0.0,1.0);
        vec3 Lin=(ambient*mix(0.25,1.0,skyLM)+direct*0.25*daylight*skyLM);
        float sh=shadowHard((gbufferModelViewInverse*vec4(pS,1.0)).xyz);

        if(!eyeInWater){
            vec3 pB0=viewPosAt(uv,d1);
            float thick0=(d1>=1.0)?64.0:max(length(pB0-pS),0.001);
            float lin0=-pS.z;
            float lin1=(d1>=1.0)?lin0+64.0:-pB0.z;
            float shore=smoothstep(0.0,SHORE_FADE_DEPTH*(1.0+lin0*0.02),max(lin1-lin0,0.0));
            vec2 off=(Nv-upV*dot(Nv,upV)).xy*0.06*REFRACTION_STRENGTH*clamp(thick0,0.0,3.0)/3.0;
            off*=shore*screenEdgeFade(uv);
            off/=max(1.0,lin0*0.05);
            vec2 uvR=clamp(uv+off,vec2(0.001),vec2(0.999));
            float dR=texture(depthtex1,uvR).r;
            if(!isWaterAt(uvR)||dR<d0||dR<texture(depthtex0,uvR).r){uvR=uv;dR=d1;}
            vec3 pB=viewPosAt(uvR,dR);
            float thick=(dR>=1.0)?64.0:clamp(length(pB-pS),0.001,64.0);
            vec3 T=exp(-sigE*thick);
            vec3 behind=texture(colortex3,uvR).rgb;
            if(WATER_DISPERSION>0.0&&uvR!=uv){
                vec2 dOff=off*0.12*WATER_DISPERSION;
                vec2 uvRr=clamp(uvR-dOff,vec2(0.001),vec2(0.999));
                vec2 uvRb=clamp(uvR+dOff,vec2(0.001),vec2(0.999));
                if(isWaterAt(uvRr)&&texture(depthtex1,uvRr).r>=d0) behind.r=texture(colortex3,uvRr).r;
                if(isWaterAt(uvRb)&&texture(depthtex1,uvRb).r>=d0) behind.b=texture(colortex3,uvRb).b;
            }
            vec3 transmit=safe3(behind)*T+(sigS/sigE)*Lin*(1.0-T);

            vec3 R=reflect(V,Nv);
            vec3 Rw=mat3(gbufferModelViewInverse)*R;
            if(Rw.y<0.02){Rw.y=0.02;R=mat3(gbufferModelView)*normalize(Rw);}
            vec3 skyRefl=skyReflection(normalize(R))*mix(0.08,1.0,skyLM);
            float allow=shore*(1.0-smoothstep(48.0,128.0,lin0));
            vec3 reflection=reflectScene(pS,normalize(R),skyRefl,allow);
            float F=schlick(max(dot(-V,Nv),0.0),0.02)*REFLECTION_STRENGTH;

            vec3 H=normalize(lightDirV-V);
            float NdotH=max(dot(Nv,H),0.0);
            float NdotL=max(dot(Nv,lightDirV),0.0);
            float sp=2600.0;
            float FH=schlick(max(dot(H,-V),0.0),0.02);
            vec3 slope=(Nv-upV*dot(Nv,upV))*0.035*WATER_DISPERSION;
            vec3 Nr=normalize(Nv+slope),Nb=normalize(Nv-slope);
            vec3 specRGB=vec3(pow(max(dot(Nr,H),0.0),sp),pow(NdotH,sp),pow(max(dot(Nb,H),0.0),sp))*(sp+8.0)/25.1327412*NdotL;
            vec3 glint=direct*specRGB*FH*sh*skyLM*WATER_SPECULAR*daylight*1.8;
#ifdef MOON_ROAD
            if(daylight<0.999){
                vec3 wpS=(gbufferModelViewInverse*vec4(pS,1.0)).xyz+cameraPosition;
                vec3 NvLow=normalize(mat3(gbufferModelView)*waterNormalLow(wpS.xz,frameTimeCounter*WAVE_SPEED));
                vec3 moonV=normalize(moonPosition);
                float moonUp=smoothstep(-0.02,0.05,dot(moonV,upV));
  #ifdef BLACK_HOLE
                vec3 moonRad=vec3(0.90,0.60,0.30)*1.6*BLACK_HOLE_BRIGHTNESS;
  #else
                vec3 moonRad=vec3(0.24,0.32,0.48)*6.0*moonPhaseBrightness()*MOON_BRIGHTNESS;
  #endif
                float road=ggxSpec(NvLow,-V,moonV,MOON_ROAD_WIDTH);
                glint+=moonRad*road*sh*skyLM*moonUp*(1.0-daylight)*MOON_ROAD_STRENGTH;
            }
#endif
            glint=safe3(min(glint,vec3(60.0)));
            col=mix(transmit,reflection,F)+glint;
        }else{
            vec3 Nd=-Nv;
            if(dot(Nd,V)>0.0) Nd=-Nd;
            float cosI=clamp(dot(-V,Nd),0.0,1.0);
            float F=fresnelDielectric(cosI,1.333);
            vec3 fogCol=(sigS/sigE)*Lin;
            vec3 R=normalize(reflect(V,Nd));
            vec3 reflection=fogCol;
            vec2 hitUV;float hitFade;
            if(traceSSR(pS,R,hitUV,hitFade)&&!isWaterAt(hitUV)){
                vec3 hitP=viewPosAt(hitUV,texture(depthtex1,hitUV).r);
                float L=max(length(hitP-pS),0.001);
                vec3 Tr=exp(-sigEf*L);
                vec3 hitCol=safe3(texture(colortex3,hitUV).rgb);
                reflection=mix(reflection,hitCol*Tr+fogCol*(1.0-Tr),clamp(hitFade,0.0,1.0));
            }
            vec3 transmit=vec3(0.0);
            if(F<0.9999){
                vec3 rt=normalize(refract(V,Nd,1.333));
                float L=(d1>=1.0)?64.0:max(length(viewPosAt(uv,d1)-pS),0.001);
                vec3 target=pS+rt*L;
                vec3 s=toScreen(target);
                vec2 sUV=mix(uv,s.xy,screenEdgeFade(s.xy)*screenEdgeFade(uv));
                bool ok=target.z<-near&&onScreen(sUV)&&isWaterAt(sUV);
                if(ok){
                    transmit=safe3(texture(colortex3,clamp(sUV,vec2(0.001),vec2(0.999))).rgb);
                }else{
                    transmit=(d1>=1.0)?skyReflection(rt):base;
                }
                transmit*=mix(0.15,1.0,skyLM);
            }
            col=mix(safe3(transmit),reflection,F);
        }
        vec3 texLin=pow(max(tData.rgb,vec3(0.0)),vec3(2.2));
        float NdotLs=abs(dot(Nv,lightDirV));
        vec3 surfLight=ambient*mix(0.25,1.0,skyLM)+direct*NdotLs*sh*skyLM*(eyeInWater?0.5:1.0);
        col=mix(col,texLin*surfLight,WATER_TEXTURE_STRENGTH);
    }
    else if(transPix){
        // ================= Glass / stained glass / ice =================
        vec3 pS=viewPosAt(uv,d0);
        vec3 V=normalize(pS);
        vec3 Nv=normalize(mat3(gbufferModelView)*octDecode(wData.xy));
        if(dot(Nv,V)>0.0) Nv=-Nv;
        float skyLM=clamp((wData.a-0.2)/0.8,0.0,1.0);
        float blockLM=wData.z;
        vec3 filt=tData.rgb*tData.rgb;
        bool ice=(kind==KIND_ICE);
        float F0=ice?0.018:0.04;
        vec3 wp=(gbufferModelViewInverse*vec4(pS,1.0)).xyz+cameraPosition;
        if(ice){
            vec2 g=vec2(vnoise(wp.xz*1.7+wp.y)-0.5,vnoise(wp.zx*1.7-wp.y+3.1)-0.5);
            Nv=normalize(Nv+mat3(gbufferModelView)*vec3(g.x,0.0,g.y)*0.12);
        }
        vec2 off=ice?(Nv.xy*0.035*REFRACTION_STRENGTH)/max(1.0,-pS.z*0.05):vec2(0.0);
        off*=screenEdgeFade(uv);
        vec2 uvR=clamp(uv+off,vec2(0.001),vec2(0.999));
        if(texture(depthtex1,uvR).r<d0) uvR=uv;
        float haze=(kind==KIND_GLASS?1.0:(kind==KIND_STAINED?0.6:0.4))*GLASS_HAZE*(1.0-smoothstep(8.0,48.0,-pS.z)*0.5);
        vec3 behind=safe3(textureLod(colortex3,uvR,haze).rgb);
        vec3 transmit=behind*filt;
        vec3 blCol=kelvinRGB(float(BLOCKLIGHT_TEMP))*blockLightCurve(blockLM);
        vec3 surfLight=ambient*skyLM*skyLM+blCol+direct*shadowHard(wp-cameraPosition)*max(dot(Nv,lightDirV),0.0)*skyLM;
        transmit+=(vec3(1.0)-filt)*surfLight*0.12;
        if(ice) transmit+=vec3(0.02,0.06,0.10)*surfLight*ICE_SSS;
        vec3 R=normalize(reflect(V,Nv));
        vec3 skyRefl=skyReflection(R)*mix(0.10,1.0,skyLM*skyLM);
        vec3 reflection=reflectScene(pS,R,skyRefl,1.0);
        float F=schlick(max(dot(-V,Nv),0.0),F0);
        vec3 H=normalize(lightDirV-V);
        float spc=pow(max(dot(Nv,H),0.0),ice?600.0:1500.0)*(ice?600.0:1500.0)/25.0*max(dot(Nv,lightDirV),0.0);
        vec3 glint=safe3(min(direct*spc*F*skyLM,vec3(30.0)));
        col=mix(safe3(transmit),reflection,F)+glint;
    }
    else if(d0<1.0&&!eyeInWater){
        // ================= Puddles, polished stone, gems, metals, LabPBR =================
        vec4 rp=texture(colortex8,uv);
        float rough=rp.g;
        if(rp.r>0.001&&rough<0.6){
            vec3 p=viewPosAt(uv,d0);
            vec3 V=normalize(p);
            vec3 upV=mat3(gbufferModelView)*vec3(0.0,1.0,0.0);
            vec3 n=gbDetailNormal(texture(colortex2,uv));
            n=normalize(mix(n,upV,rp.b));
            if(rp.b>0.0&&rainStrength>0.0){
                vec3 wp=(gbufferModelViewInverse*vec4(p,1.0)).xyz+cameraPosition;
                vec2 cell=floor(wp.xz*1.5);
                vec2 f=fract(wp.xz*1.5)-0.5;
                float ph=fract(frameTimeCounter*0.9+hash12(cell));
                float ring=sin((length(f)-ph*0.6)*45.0)*exp(-ph*3.0)*(1.0-smoothstep(0.2,0.5,length(f)));
                vec2 grad=f/max(length(f),1e-3)*ring*0.06*rainStrength;
                n=normalize(n+mat3(gbufferModelView)*vec3(grad.x,0.0,grad.y));
            }
            vec3 R=reflect(V,n);
            vec3 Rw=mat3(gbufferModelViewInverse)*R;
            if(Rw.y<0.02&&rp.b>0.0){Rw.y=0.02;R=mat3(gbufferModelView)*normalize(Rw);}
            float sl=texture(colortex1,uv).g;
            vec3 skyRefl=skyReflection(normalize(R))*sl*sl;
            vec3 refl=reflectScene(p,normalize(R),skyRefl,rough<0.35?(1.0-rough/0.35):0.0);
            float F=schlick(max(dot(-V,n),0.0),rp.r)*(1.0-rough)*(1.0-rough);
            if(rp.a>0.5) refl*=pow(texture(colortex0,uv).rgb,vec3(2.2));
            col=mix(col,refl,clamp(F,0.0,1.0));
        }
    }

    if(eyeInWater){
        vec3 Vv=normalize(viewPosAt(uv,d0>=1.0?0.9999:d0));
        vec3 Vw=normalize(mat3(gbufferModelViewInverse)*Vv);
        vec3 Lw=normalize(mat3(gbufferModelViewInverse)*lightDirV);
        float cosT=dot(Vw,Lw);
        float dist=(d0>=1.0)?96.0:max(length(viewPosAt(uv,d0)),0.001);
        float sunVis=eyeSky*mix(0.2,1.0,daylight)*smoothstep(-0.05,0.15,Lw.y);
        vec3 Lamb=ambient*mix(0.15,1.0,eyeSky);
        vec3 Lsun=direct*0.35*sunVis;
        float phaseN=mix(1.0,hgPhase(cosT,UNDERWATER_MIE_G)*12.5663706,UNDERWATER_MIE);
        vec3 albedoW=(sigSf*UNDERWATER_FOG_DENSITY)/max(sigEf,vec3(1e-4));
        vec3 fogCol=albedoW*(Lamb+Lsun*phaseN);
        vec3 T=exp(-sigEf*dist);
        col=col*T+fogCol*(1.0-T);
#ifdef UNDERWATER_GODRAYS
        vec3 Lr=refract(-Lw,vec3(0.0,1.0,0.0),1.0/1.333);
        vec3 Ldown=normalize(mix(vec3(0.0,-1.0,0.0),(dot(Lr,Lr)>1e-4)?normalize(Lr):vec3(0.0,-1.0,0.0),0.45*daylight));
        float maxD=min(dist,40.0);
        float dt=maxD/float(GODRAY_SAMPLES);
        float jit=ign(gl_FragCoord.xy);
        float t0=frameTimeCounter*WAVE_SPEED;
        bool hitGeo=d0<1.0;
        float acc=0.0;
        for(int i=0;i<GODRAY_SAMPLES;i++){
            float t=(float(i)+jit)*dt;
            vec3 rel=Vw*t;
            vec3 wp=rel+cameraPosition;
            vec2 q=wp.xz-Ldown.xz/min(Ldown.y,-0.2)*wp.y;
            float cur=lightCurtains(q,t0);
            float vis=mix(0.35,1.0,shadowHard(rel));
            float endFade=hitGeo?smoothstep(0.0,2.5,dist-t):1.0;
            acc+=cur*vis*endFade*exp(-sigEf.g*t)*dt;
        }
        float lookUp=0.45+0.55*smoothstep(-0.3,0.9,Vw.y);
        float sunBoost=1.0+0.8*pow(max(cosT,0.0),4.0)*daylight;
        vec3 curtainCol=(Lamb*1.4+Lsun*0.9)*vec3(0.80,0.97,1.0);
        col+=acc*sigSf*curtainCol*lookUp*sunBoost*1.6*GODRAY_STRENGTH*mix(0.25,1.0,eyeSky);
#endif
    }
    col=safe3(col);
    outColor=vec4(col,1.0);
}
