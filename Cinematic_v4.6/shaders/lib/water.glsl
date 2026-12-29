#ifndef CINE_WATER_GLSL
#define CINE_WATER_GLSL
// Requires lib/settings.glsl and lib/noise.glsl. Positions are absolute world XZ in blocks.

// Gerstner wave set: xy = direction, z = wavelength (blocks), w = amplitude (blocks)
const vec4 GW0=vec4( 0.96, 0.28, 11.0, 0.050);
const vec4 GW1=vec4(-0.37, 0.93,  6.3, 0.032);
const vec4 GW2=vec4( 0.71,-0.70,  3.7, 0.020);
const vec4 GW3=vec4(-0.88,-0.47,  2.2, 0.011);
// long ocean swells
const vec4 GW4=vec4( 0.83, 0.56, 27.0, 0.075);
const vec4 GW5=vec4( 0.20,-0.98, 17.0, 0.040);
// sum of all amplitudes (keeps the displaced surface under the block top)
const float GW_AMP_SUM=0.228;

void gerstnerOne(vec4 w,vec2 p,float t,inout float h,inout vec3 n){
    vec2 D=normalize(w.xy);
    float k=6.2831853/(w.z*WAVE_SCALE);
    float A=w.w*WAVE_HEIGHT*WAVE_SCALE;
    float speed=sqrt(9.8*k)*0.55;
    float Q=0.55/max(k*A*4.0,1e-4);
    Q=min(Q,1.0);
    float ph=k*dot(D,p)-speed*t;
    float s=sin(ph),c=cos(ph);
    h+=A*s;
    n.x-=D.x*k*A*c;
    n.z-=D.y*k*A*c;
    n.y-=Q*k*A*s;
}
float gerstnerHeight(vec2 p,float t,out vec3 n){
    float h=0.0;n=vec3(0.0,1.0,0.0);
    gerstnerOne(GW0,p,t,h,n);
    gerstnerOne(GW1,p,t,h,n);
    gerstnerOne(GW2,p,t,h,n);
    gerstnerOne(GW3,p,t,h,n);
    gerstnerOne(GW4,p,t,h,n);
    gerstnerOne(GW5,p,t,h,n);
    return h;
}
// Two counter-moving FBM layers of small ripples.
float rippleFbm(vec2 p,float t,int octaves){
    vec2 q=p/WAVE_SCALE*1.6;
    float sum=0.0,amp=0.5,norm=0.0;
    mat2 rot=mat2(0.80,0.60,-0.60,0.80);
    vec2 drift=vec2(0.31,0.17)*t;
    for(int i=0;i<7;i++){
        if(i>=octaves) break;
        float a=vnoise(q+drift);
        float b=vnoise(q*1.13-drift*0.83+17.3);
        sum+=amp*(a+b-1.0);
        norm+=amp;
        q=rot*q*2.03;
        drift*=1.35;
        amp*=0.5;
    }
    return sum/max(norm,1e-4);
}
float rippleAmp(){return 0.014*RIPPLE_STRENGTH*WAVE_HEIGHT;}

// Full surface normal (world space, +Y up). detail: 1 near camera, ->0 far away (anti-shimmer).
vec3 waterNormal(vec2 p,float t,float detail){
    vec3 n;
    gerstnerHeight(p,t,n);
    float e=0.035*WAVE_SCALE;
    float a=rippleAmp()*detail;
    if(a>0.0){
        float hx1=rippleFbm(p+vec2(e,0.0),t,RIPPLE_OCTAVES);
        float hx0=rippleFbm(p-vec2(e,0.0),t,RIPPLE_OCTAVES);
        float hz1=rippleFbm(p+vec2(0.0,e),t,RIPPLE_OCTAVES);
        float hz0=rippleFbm(p-vec2(0.0,e),t,RIPPLE_OCTAVES);
        n.x-=a*(hx1-hx0)/(2.0*e);
        n.z-=a*(hz1-hz0)/(2.0*e);
    }
    return normalize(n);
}
// Smoothed normal for the moon road: big swells + only 2 soft ripple octaves.
vec3 waterNormalLow(vec2 p,float t){
    vec3 n;
    gerstnerHeight(p,t,n);
    float e=0.12*WAVE_SCALE;
    float a=rippleAmp()*0.6;
    if(a>0.0){
        float hx1=rippleFbm(p+vec2(e,0.0),t,2);
        float hx0=rippleFbm(p-vec2(e,0.0),t,2);
        float hz1=rippleFbm(p+vec2(0.0,e),t,2);
        float hz0=rippleFbm(p-vec2(0.0,e),t,2);
        n.x-=a*(hx1-hx0)/(2.0*e);
        n.z-=a*(hz1-hz0)/(2.0*e);
    }
    return normalize(n);
}
// Height field used for caustics (cheaper ripple octaves).
float causticHeight(vec2 p,float t){
    vec3 dummy;
    return gerstnerHeight(p,t,dummy)+rippleAmp()*rippleFbm(p,t,3);
}
// Caustics from the Jacobian of light refracted through the surface:
// light converges where the refracted grid shrinks (det -> 0).
float caustics(vec2 p,float depth,float t,float blur){
    float e=0.10*WAVE_SCALE*blur; // larger e = softer, wider caustic filaments
    float c =causticHeight(p,t);
    float px=causticHeight(p+vec2(e,0.0),t),nx=causticHeight(p-vec2(e,0.0),t);
    float pz=causticHeight(p+vec2(0.0,e),t),nz=causticHeight(p-vec2(0.0,e),t);
    float pp=causticHeight(p+vec2(e,e),t),pn=causticHeight(p+vec2(e,-e),t);
    float np=causticHeight(p+vec2(-e,e),t),nn=causticHeight(p+vec2(-e,-e),t);
    float hxx=(px-2.0*c+nx)/(e*e);
    float hzz=(pz-2.0*c+nz)/(e*e);
    float hxz=(pp-pn-np+nn)/(4.0*e*e);
    float s=depth*0.25*2.5*CAUSTICS_FOCUS; // (1 - 1/1.333) ~ 0.25 refraction bend
    float det=(1.0+s*hxx)*(1.0+s*hzz)-(s*hxz)*(s*hxz);
    float inten=1.0/max(abs(det),0.12);
    return clamp(inten,0.0,4.0);
}
#endif
