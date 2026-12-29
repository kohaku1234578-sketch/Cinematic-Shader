#version 330 compatibility
#include "/lib/settings.glsl"
// shadowcolor0 = colour of the nearest caster (coloured light through stained glass).
uniform sampler2D gtexture;
in vec2 uv;
in vec4 tint;
flat in int sid;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 shadowColor;
void main(){
    if(sid==10001){shadowColor=vec4(1.0,1.0,1.0,0.0);return;}
    vec4 a=texture(gtexture,uv)*tint;
    if(sid==10010){shadowColor=vec4(1.0,1.0,1.0,0.05);return;}
    if(sid==10012){shadowColor=vec4(0.80,0.90,1.00,0.25);return;}
#ifdef DOOR_LIGHTPROOF
    // doors / trapdoors are light-tight in the shadow map: no sunlight through their window holes
    if(sid==10021||sid==10022){shadowColor=vec4(0.0,0.0,0.0,1.0);return;}
#endif
    if(a.a<0.1) discard;
    shadowColor=a;
}
