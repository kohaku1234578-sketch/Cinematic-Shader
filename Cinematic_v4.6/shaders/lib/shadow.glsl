#ifndef CINE_SHADOW_GLSL
#define CINE_SHADOW_GLSL
// Sun / moon shadow map only. Visibility uses shadowtex1 (opaque casters), so water / glass never
// block the light; shadowtex0 + shadowcolor0 colour the light through stained glass.
float shadowDepthPerBlock(){
    return 0.5*abs(shadowProjection[2][2]);
}
// World size (blocks) of one shadow texel at this point of the distorted map.
float shadowTexelWorld(vec2 ndcXY){
    float base=2.0/(float(shadowMapResolution)*abs(shadowProjection[0][0]));
    float f=shadowDistortFactor(ndcXY);
    float radial=f*f/max(1.0-SHADOW_DISTORTION,0.05);
    return base*max(radial,f);
}
vec3 shadowNDC(vec3 worldRel){
    vec4 sc=shadowProjection*(shadowModelView*vec4(worldRel,1.0));
    return sc.xyz/sc.w;
}
// Single tap, used by volumetric rays and water glints.
float shadowHard(vec3 worldRel){
    vec3 ndc=shadowNDC(worldRel);
    vec3 q=vec3(distortShadow(ndc.xy),ndc.z)*0.5+0.5;
    if(any(lessThan(q,vec3(0.001)))||any(greaterThan(q,vec3(0.999)))) return 1.0;
    float bias=shadowDepthPerBlock()*shadowTexelWorld(ndc.xy)*1.5;
    return step(q.z-bias,texture(shadowtex1,q.xy).r);
}
// Soft PCF with Normal-Offset + Slope-Scaled depth bias. eye/n/l in view space.
float shadowAt(vec3 eye,vec3 n,vec3 l){
#ifdef SHADOWS_ENABLED
    float NdotL=dot(n,l);
    if(NdotL<=0.0) return 0.0;
    NdotL=clamp(NdotL,0.0,1.0);
    float sinT=sqrt(max(1.0-NdotL*NdotL,0.0));
    float tanT=min(sinT/max(NdotL,1e-3),6.0);
    vec3 wp0=(gbufferModelViewInverse*vec4(eye,1.0)).xyz;
    vec3 ndc0=shadowNDC(wp0);
    float texelW=shadowTexelWorld(ndc0.xy);
    float normalOffset=min(texelW*(0.6+1.6*sinT)*SHADOW_BIAS,0.6);
    vec3 wp=(gbufferModelViewInverse*vec4(eye+n*normalOffset,1.0)).xyz;
    vec3 ndc=shadowNDC(wp);
    vec3 q=vec3(distortShadow(ndc.xy),ndc.z)*0.5+0.5;
    if(any(lessThan(q,vec3(0.001)))||any(greaterThan(q,vec3(0.999)))) return 1.0;
    float radius=(0.6+1.4*clamp(length(eye)/shadowDistance,0.0,1.0))*SHADOW_SOFTNESS;
    float bias=shadowDepthPerBlock()*texelW*(0.5+0.5*radius)*(0.3+tanT)*SHADOW_BIAS
              +shadowDepthPerBlock()*0.002;
    bias=min(bias,shadowDepthPerBlock()*1.0);
    float rot=hash21(gl_FragCoord.xy)*6.2831853;
    float sum=0.0;
    for(int i=0;i<SHADOW_SAMPLES;i++){
        float a=rot+float(i)*2.39996323;
        float r=sqrt((float(i)+0.5)/float(SHADOW_SAMPLES));
        vec2 offset=vec2(cos(a),sin(a))*r*radius/float(shadowMapResolution);
        sum+=step(q.z-bias,texture(shadowtex1,q.xy+offset).r);
    }
    float shade=sum/float(SHADOW_SAMPLES);
    float fade=smoothstep(0.80,1.0,length(wp.xz)/shadowDistance);
    return mix(shade,1.0,fade);
#else
    return 1.0;
#endif
}
// Colour of the light after passing translucent casters (stained glass ...). 1 = no filter.
vec3 shadowTint(vec3 eye,vec3 n){
#ifdef COLORED_SHADOWS
    vec3 wp=(gbufferModelViewInverse*vec4(eye+n*0.05,1.0)).xyz;
    vec3 ndc=shadowNDC(wp);
    vec3 q=vec3(distortShadow(ndc.xy),ndc.z)*0.5+0.5;
    if(any(lessThan(q,vec3(0.001)))||any(greaterThan(q,vec3(0.999)))) return vec3(1.0);
    float bias=shadowDepthPerBlock()*shadowTexelWorld(ndc.xy)*2.0;
    float d0=texture(shadowtex0,q.xy).r;
    float d1=texture(shadowtex1,q.xy).r;
    if(d0<q.z-bias&&d0<d1-1e-5){
        vec4 c=texture(shadowcolor0,q.xy);
        vec3 lin=pow(c.rgb,vec3(2.2));
        lin/=max(max(lin.r,max(lin.g,lin.b)),1e-3);
        return mix(vec3(1.0),lin,clamp(c.a,0.0,1.0)*0.85);
    }
#endif
    return vec3(1.0);
}
#endif
