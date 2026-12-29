#ifndef CINE_CLOUDS_GLSL
#define CINE_CLOUDS_GLSL
// Volumetric clouds (ray marched) + planar version for reflections and cloud shadows.
float cloudThickness(){return CLOUD_THICKNESS*(1.0+0.35*rainStrength);}
float cloudCoverage(){return clamp(CLOUD_COVERAGE+0.42*rainStrength,0.0,0.97);}
vec3 cloudWind(){
    float t=frameTimeCounter*CLOUD_SPEED;
    return vec3(t*6.0,0.0,t*2.4);
}
int cloudSteps(){
    return CLOUD_QUALITY<=4 ? 4+4*CLOUD_QUALITY : 8+12*(CLOUD_QUALITY-3);   // 8 12 16 20 32 44
}
int cloudLightSteps(){
    return CLOUD_QUALITY<=2 ? 3 : (CLOUD_QUALITY<=4 ? 4 : 6);
}
float worley3(vec3 p){
    vec3 i=floor(p),f=fract(p);
    float d=1.0;
    for(int z=-1;z<=1;z++)
    for(int y=-1;y<=1;y++)
    for(int x=-1;x<=1;x++){
        vec3 o=vec3(float(x),float(y),float(z));
        vec3 r=o+hash33(i+o)-f;
        d=min(d,dot(r,r));
    }
    return sqrt(d);
}
float cloudHeightProfile(float h){
    return smoothstep(0.0,0.10,h)*(1.0-smoothstep(0.45,1.0,h));
}
float cloudDensity(vec3 p,bool detail){
    float h=(p.y-CLOUD_ALTITUDE)/cloudThickness();
    if(h<=0.0||h>=1.0) return 0.0;
    vec3 q=p+cloudWind();
    float base=smoothstep(0.25,0.75,fbm3(q*0.0011,4));
    float cov=cloudCoverage();
    float d=clamp((base-(1.0-cov))/max(cov,0.05),0.0,1.0);
    d*=cloudHeightProfile(h);
    d-=h*0.12;
    if(d<=0.0) return 0.0;
    if(detail){
        float w=worley3(q*0.011+vec3(0.0,frameTimeCounter*0.004*CLOUD_SPEED,0.0));
        float w2=worley3(q*0.031);
        d-=(w*0.65+w2*0.35)*0.42*(1.0-d);
        if(d<=0.0) return 0.0;
    }
    return d*0.075*CLOUD_DENSITY*(1.0+0.6*rainStrength);
}
float hgCloud(float c,float g){
    float g2=g*g;
    return (1.0-g2)/pow(max(1.0+g2-2.0*g*c,1e-4),1.5);
}
float cloudLightDepth(vec3 p,vec3 L){
    float od=0.0;
    float stepL=cloudThickness()*0.06;
    int n=cloudLightSteps();
    for(int i=0;i<6;i++){
        if(i>=n) break;
        p+=L*stepL;
        od+=cloudDensity(p,false)*stepL;
        stepL*=1.6;
    }
    return od;
}
// Marches up to maxT (first surface) -> the cloud sea hides the ground when flying above it.
vec4 renderClouds(vec3 dirW,float jitter,float maxT,out float refDist){
    refDist=-1.0;
    float y0=CLOUD_ALTITUDE,y1=CLOUD_ALTITUDE+cloudThickness();
    float cy=cameraPosition.y;
    float dy=(abs(dirW.y)<1e-4)?1e-4:dirW.y;
    float tA=(y0-cy)/dy,tB=(y1-cy)/dy;
    float tmin=max(min(tA,tB),0.0),tmax=max(tA,tB);
    bool inside=cy>y0&&cy<y1;
    if(inside){tmin=0.0;tmax=min(tmax,900.0);}
    tmax=min(min(tmax,tmin+3500.0),maxT);
    if(tmax<=tmin||tmin>16000.0) return vec4(0.0,0.0,0.0,1.0);
    int steps=cloudSteps();
    float dt=(tmax-tmin)/float(steps);
    float daylight=getDaylight();
    vec3 L=(daylight>0.5)?sunDirWorld():normalize(mat3(gbufferModelViewInverse)*moonPosition);
    vec3 lightCol=getDirectColor(daylight)*2.2;
    vec3 amb=getAmbientColor(daylight);
    float cosT=dot(dirW,L);
    float phase=min(mix(hgCloud(cosT,0.80),hgCloud(cosT,-0.25),0.35),12.0);
    vec3 S=vec3(0.0);
    float T=1.0;
    float tw=0.0,wsum=0.0;
    float t=tmin+dt*jitter;
    for(int i=0;i<48;i++){
        if(i>=steps||T<0.02) break;
        vec3 p=cameraPosition+dirW*t;
        float dens=cloudDensity(p,true);
        if(dens>1e-4){
            float h=clamp((p.y-y0)/cloudThickness(),0.0,1.0);
            float od=cloudLightDepth(p,L);
            float beer=exp(-od);
            float powder=1.0-exp(-od*2.0);
            float direct=beer*mix(1.0,powder*2.0,0.45)*phase;
            float multi=exp(-od*0.25)*0.30;
            vec3 radiance=lightCol*(direct+multi)+amb*mix(0.55,1.35,h)*2.2;
            float a=1.0-exp(-dens*dt);
            S+=T*a*radiance;
            tw+=T*a*t;wsum+=T*a;
            T*=1.0-a;
        }
        t+=dt;
    }
    refDist=(wsum>1e-4)?tw/wsum:0.5*(tmin+tmax);
    float fade=exp(-tmin*0.00022*(1.0+2.0*rainStrength));
    return vec4(S*fade,mix(1.0,T,fade));
}
vec4 cloudsPlanar(vec3 dirW){
    if(dirW.y<=0.01) return vec4(0.0,0.0,0.0,1.0);
    float ymid=CLOUD_ALTITUDE+cloudThickness()*0.4;
    float t=(ymid-cameraPosition.y)/dirW.y;
    if(t<=0.0) return vec4(0.0,0.0,0.0,1.0);
    vec3 p=cameraPosition+dirW*t;
    float d=cloudDensity(p,false);
    float T=exp(-d*cloudThickness()*0.6);
    float daylight=getDaylight();
    vec3 col=getAmbientColor(daylight)*2.4+getDirectColor(daylight)*1.3;
    float fade=exp(-t*0.00022*(1.0+2.0*rainStrength));
    return vec4(col*(1.0-T)*fade,mix(1.0,T,fade));
}
float cloudShadow(vec3 worldPos,vec3 L){
#if defined(CLOUD_SHADOWS)&&defined(VOLUMETRIC_CLOUDS)
    if(L.y<0.02) return 1.0;
    float ymid=CLOUD_ALTITUDE+cloudThickness()*0.4;
    float t=(ymid-worldPos.y)/L.y;
    if(t<0.0) return 1.0;
    float d=cloudDensity(worldPos+L*t,false);
    return mix(1.0,exp(-d*cloudThickness()*0.5),CLOUD_SHADOW_STRENGTH);
#else
    return 1.0;
#endif
}
vec3 skyReflection(vec3 d){
    vec3 s=skyEx(d,SKY_MODE_REFLECT);
#if defined(VOLUMETRIC_CLOUDS)&&defined(CLOUD_REFLECTIONS)
    vec4 c=cloudsPlanar(normalize(mat3(gbufferModelViewInverse)*d));
    s=s*c.a+c.rgb;
#endif
    return s;
}
#endif
