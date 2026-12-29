#ifndef CINE_LIGHTCOLOR_GLSL
#define CINE_LIGHTCOLOR_GLSL
// Shared light colours (time of day + weather). Include AFTER lib/sky.glsl.
vec3 sunDirWorld(){return normalize(mat3(gbufferModelViewInverse)*sunPosition);}
float getDaylight(){
    return smoothstep(-0.08,0.12,sunDirWorld().y);
}
// Atmospheric transmittance along the sun ray: white at noon, golden low, orange-red at the horizon.
vec3 sunTransmittance(float sinE){
    float m=min(1.0/(max(sinE,0.0)+0.035),40.0);
    return exp(-vec3(0.020,0.045,0.110)*m);
}
vec3 getSunColor(){
    float s=sunDirWorld().y;
    vec3 c=vec3(1.43,1.32,1.25)*sunTransmittance(s)*smoothstep(-0.06,0.04,s)*SUNLIGHT_STRENGTH;
    float eve=eveningGlow()*clamp(SUNSET_INTENSITY/1.5,0.0,2.0);
    c*=mix(vec3(1.0),vec3(1.30,0.82,0.48),clamp(eve,0.0,1.0));
    c*=mix(1.0,0.55+0.4*SUNRISE_INTENSITY,morningGlow());
    return c;
}
vec3 getMoonColor(){
    return vec3(0.13,0.19,0.30)*MOONLIGHT_STRENGTH*(0.35+0.65*moonPhaseBrightness());
}
float weatherDim(){return 1.0-0.82*rainStrength;}
vec3 getDirectColor(float daylight){
    return mix(getMoonColor(),getSunColor(),daylight)*weatherDim();
}
vec3 getAmbientColor(float daylight){
    vec3 dayTint=max(mix(vec3(0.32,0.32,0.32),vec3(0.22,0.30,0.43),SHADOW_BLUE_TINT),vec3(0.0));
    float s=sunDirWorld().y;
    float golden=(1.0-smoothstep(0.02,0.30,s))*daylight;
    vec3 day=mix(dayTint,vec3(0.20,0.15,0.17),min(golden*0.75*TWILIGHT_STRENGTH,1.0));
    day=mix(day,vec3(0.26,0.15,0.11),clamp(eveningGlow()*0.55*SUNSET_INTENSITY/1.5,0.0,0.8));
    vec3 c=mix(vec3(0.025,0.040,0.075),day,daylight)*SKYLIGHT_STRENGTH;
    float l=dot(c,vec3(0.2126,0.7152,0.0722));
    return mix(c,vec3(l)*vec3(0.92,0.97,1.05)*0.85,rainStrength*0.8);
}
// Warm artificial light, colour temperature in Kelvin -> linear RGB with luminance 1.
vec3 kelvinRGB(float k){
    k=clamp(k,1000.0,15000.0)/100.0;
    float r=k<=66.0?1.0:clamp(1.29293618606*pow(k-60.0,-0.1332047592),0.0,1.0);
    float g=k<=66.0?clamp(0.39008157876*log(k)-0.63184144378,0.0,1.0)
                   :clamp(1.12989086089*pow(k-60.0,-0.0755148492),0.0,1.0);
    float b=k>=66.0?1.0:(k<=19.0?0.0:clamp(0.54320678911*log(k-10.0)-1.19625408914,0.0,1.0));
    vec3 c=pow(vec3(r,g,b),vec3(2.2));
    return c/max(dot(c,vec3(0.2126,0.7152,0.0722)),1e-3);
}
// v3.4: block light intensity from the light map, evaluated per pixel with a smooth curve.
// Vanilla light falls 1 level per block; pow(x, curve) turns that into a soft, physical-looking falloff.
float blockLightCurve(float l){
    l=clamp(l,0.0,1.0);
    return (pow(l,BLOCKLIGHT_CURVE)*1.15+l*l*l*l*l*0.6)*BLOCKLIGHT_STRENGTH;
}
// Water optical coefficients per block (≈ per metre).
vec3 waterAbsorb(){return vec3(0.30,0.055,0.026)*WATER_ABSORPTION;}
vec3 waterScatter(){return vec3(0.010,0.022,0.030)*WATER_SCATTERING;}
vec3 waterTurbidity(){return vec3(0.075,0.090,0.090)*UNDERWATER_TURBIDITY;}
#endif
