#version 330 compatibility
#include "/lib/settings.glsl"
// Realistic rain: thin, colourless streaks, lit in composite3.
// colortex10: r = streak intensity*0.5 (+0.5 for snow), g = block light, b = sky light, a = opacity
uniform sampler2D gtexture;
in vec2 uv;
in vec2 lm;
in vec4 tint;
/* RENDERTARGETS: 10 */
layout(location=0) out vec4 outWeather;
void main(){
    vec4 a=texture(gtexture,uv)*tint;
    if(a.a<0.01) discard;
    bool snow=a.b<a.r+0.08;
    float lum=dot(a.rgb,vec3(0.2126,0.7152,0.0722));
    float alpha=snow?a.a*0.75:smoothstep(0.35,0.95,a.a)*RAIN_OPACITY;
    if(alpha<0.004) discard;
    float inten=clamp(lum*1.3,0.0,1.0);
    outWeather=vec4(inten*0.5+(snow?0.5:0.0),lm.x,lm.y,alpha);
}
