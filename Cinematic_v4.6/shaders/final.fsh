#version 330 compatibility
// Final: eye adaptation -> bloom / light flood -> lens flare -> exposure -> ACES
//        -> lighting preset grading -> gamma -> vignette -> film grain
#include "/lib/settings.glsl"
#include "/lib/preset.glsl"

uniform sampler2D colortex1;
uniform sampler2D colortex11;
uniform sampler2D colortex6;
uniform sampler2D colortex15;
uniform sampler2D depthtex0;
uniform mat4 gbufferProjection;
uniform mat4 gbufferModelViewInverse;
uniform vec3 sunPosition;
uniform float rainStrength;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
uniform int worldTime;
uniform int frameCounter;
uniform float viewWidth;
uniform float viewHeight;

const bool colortex6MipmapEnabled = true;

in vec2 uv;
layout(location=0) out vec4 fragColor;

vec3 aces(vec3 x){return clamp((x*(2.51*x+0.03))/(x*(2.43*x+0.59)+0.14),0.0,1.0);}
float luma(vec3 c){return dot(c,vec3(0.2126,0.7152,0.0722));}
float grainHash(vec2 p){
    vec3 p3=fract(vec3(p.xyx)*0.1031);
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.x+p3.y)*p3.z);
}
vec3 bloom(vec2 p){
    vec3 b=vec3(0.0);
    float wsum=0.0;
    for(int i=2;i<=7;i++){
        float lod=float(i);
        vec2 px=exp2(lod)/vec2(viewWidth,viewHeight);
        vec3 s=textureLod(colortex6,p+vec2( 0.7, 0.4)*px,lod).rgb
              +textureLod(colortex6,p+vec2(-0.4, 0.7)*px,lod).rgb
              +textureLod(colortex6,p+vec2(-0.7,-0.4)*px,lod).rgb
              +textureLod(colortex6,p+vec2( 0.4,-0.7)*px,lod).rgb;
        float w=1.0/(1.0+(lod-2.0)*0.5);
        b+=s*0.25*w;
        wsum+=w;
    }
    return b/wsum;
}
vec3 lensFlare(vec2 p){
    vec4 sc=gbufferProjection*vec4(sunPosition,1.0);
    if(sc.w<=0.0) return vec3(0.0);
    vec2 s=sc.xy/sc.w*0.5+0.5;
    if(any(lessThan(s,vec2(-0.1)))||any(greaterThan(s,vec2(1.1)))) return vec3(0.0);
    float sunUp=smoothstep(-0.02,0.08,normalize(mat3(gbufferModelViewInverse)*sunPosition).y);
    if(sunUp<=0.0) return vec3(0.0);
    float vis=0.0;
    for(int y=-2;y<=2;y++){
        for(int x=-2;x<=2;x++){
            vec2 q=s+vec2(float(x),float(y))*vec2(0.006*viewHeight/viewWidth,0.006);
            if(all(greaterThan(q,vec2(0.0)))&&all(lessThan(q,vec2(1.0))))
                vis+=(texture(depthtex0,q).r>=1.0)?1.0:0.0;
        }
    }
    vis/=25.0;
    vec2 sc2=clamp(s,vec2(0.001),vec2(0.999));
    vis*=smoothstep(0.6,3.0,luma(textureLod(colortex6,sc2,1.0).rgb));
    vis*=sunUp*(1.0-rainStrength);
    vis*=1.0-smoothstep(0.45,0.75,length(s-0.5));
    if(vis<=0.001) return vec3(0.0);
    vec2 asp=vec2(viewWidth/viewHeight,1.0);
    vec2 dir=vec2(0.5)-s;
    vec3 f=vec3(0.0);
    float gp[6]=float[6](0.35,0.62,0.95,1.25,1.55,1.95);
    float gr[6]=float[6](0.025,0.060,0.018,0.090,0.040,0.120);
    vec3 gc[6]=vec3[6](vec3(1.0,0.70,0.40),vec3(0.35,0.60,1.00),vec3(0.70,1.00,0.60),
                       vec3(0.90,0.50,0.85),vec3(1.00,0.85,0.50),vec3(0.40,0.70,1.00));
    for(int i=0;i<6;i++){
        vec2 g=s+dir*gp[i];
        float dd=length((p-g)*asp)/gr[i];
        f+=gc[i]*((1.0-smoothstep(0.75,1.0,dd))*0.6+(1.0-smoothstep(0.92,1.0,dd))*smoothstep(0.85,0.95,dd)*0.8)*0.035;
    }
    float rc=length((p-0.5)*asp);
    float side=max(dot(normalize((p-0.5)*asp+1e-5),normalize(-dir*asp+1e-5)),0.0);
    float hr=(rc-0.42)/0.018;
    f+=vec3(1.0,0.75,0.55)*exp(-hr*hr)*side*side*0.05;
    return f*vis*LENS_FLARE_STRENGTH;
}

void main(){
    vec3 hdr=texture(colortex6,uv).rgb;
    // weather grading / rain bloom only when the player is under the open sky (v3.5)
    // weather grading needs BOTH the player and the pixel under the open sky (product of the masks):
    // underground / in closed rooms the rain has no effect at all
    float eyeSkyW=smoothstep(0.30,0.75,float(eyeBrightnessSmooth.y)/240.0);
    float pixSkyL=(texture(depthtex0,uv).r>=1.0)?1.0:texture(colortex1,uv).g;
    float pixSkyW=smoothstep(0.55,0.85,pixSkyL);
    float rainEye=rainStrength*eyeSkyW;              // bloom: whole lens
    float rainPix=rainEye*pixSkyW;                   // colour shift: per pixel
    vec4 ad=texture(colortex15,vec2(0.5));
    float adapted=(ad.b>0.5&&!isnan(ad.r)&&ad.r>0.0)?ad.r:1.0;
#ifndef EYE_ADAPTATION
    adapted=1.0;
#endif
    // v3.6: glare = how far the eye still lags behind the new, brighter scene. It is zero once
    // adapted (v3.5 used the absolute brightness, so a bright exit kept a permanent grey wash).
    float targetE=(ad.b>0.5&&ad.a>0.0)?ad.a:adapted;
    float glare=clamp(log2(max(adapted/max(targetE,1e-4),1e-4)),0.0,3.0)*DOOR_GLARE;
    float tw=mod(float(worldTime),24000.0);
    float dm=min(abs(tw-23750.0),24000.0-abs(tw-23750.0));
    float morning=exp(-(dm/1100.0)*(dm/1100.0));
    glare*=1.0-0.75*morning;
#ifdef BLOOM
    float bloomAmt=BLOOM_STRENGTH*P_BLOOM*0.06*(1.0+rainEye*0.8+(isEyeInWater==1?1.0:0.0));
    vec3 bl=bloom(uv);
    float th=1.2*morning;
    vec3 blT=max(bl-vec3(th),vec3(0.0));
    hdr=mix(hdr,bl,clamp(bloomAmt*(1.0-morning),0.0,0.6))+blT*bloomAmt*morning*(0.35+0.5*SUNRISE_INTENSITY);
    // light flood: only the light that will be over-exposed spreads (no uniform grey wash)
    vec3 bright=max(bl*adapted-vec3(0.8),vec3(0.0))/max(adapted,1e-3);
    hdr+=bright*glare*0.35;
#endif
#ifdef LENS_FLARE
    hdr+=lensFlare(uv)*mix(1.0,0.5,morning);
#endif
    float exposure=EXPOSURE*P_EXPOSURE*adapted;
    vec3 c=hdr*exposure;
    float lum=luma(c);
    vec3 grade=mix(vec3(0.97,1.0,1.045),vec3(1.045,1.012,0.97),smoothstep(0.08,1.6,lum));
    c*=mix(vec3(1.0),grade,COLOR_GRADING);
    c=aces(c);
    c*=P_TINT;
    c*=mix(P_SHADOW_TINT,P_HIGH_TINT,smoothstep(0.05,0.75,luma(c)));
    float rd=rainPix*RAIN_DESATURATION;
    c*=mix(vec3(1.0),vec3(0.95,0.98,1.04),rd);
    float sat=SATURATION*P_SAT*(1.0-0.30*rd);
    if(texture(depthtex0,uv).r>=1.0) sat*=P_SKY_SAT;
    c=mix(vec3(luma(c)),c,sat);
    c=clamp((c-0.5)*CONTRAST*P_CONTRAST*(1.0-0.08*rd)+0.5,0.0,1.0);
    c=max(c-P_BLACK,0.0)/(1.0-P_BLACK);
    c=pow(clamp(c,0.0,1.0),vec3(1.0/GAMMA));
    c=mix(vec3(P_FADE),vec3(1.0-P_FADE*0.5),c);
    vec2 v=uv*(1.0-uv);
    float vig=pow(clamp(16.0*v.x*v.y,0.0,1.0),0.12);
    c*=mix(1.0-VIGNETTE_STRENGTH,1.0,vig);
    c+=(grainHash(gl_FragCoord.xy+float(frameCounter%64)*17.31)-0.5)*P_GRAIN;
    // selection outline (gbuffers_line): drawn last, sharp, never bloomed or blurred
    float lineM=texture(colortex11,uv).r;
    c=mix(c,vec3(0.05),clamp(lineM,0.0,1.0)*SELECTION_LINE_OPACITY);
    fragColor=vec4(clamp(c,0.0,1.0),1.0);
}
