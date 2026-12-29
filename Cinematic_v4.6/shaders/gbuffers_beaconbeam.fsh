#version 330 compatibility
// Blended overlay: writes colour only, so the data buffers of the surface underneath stay intact.
uniform sampler2D gtexture;
in vec2 uv;
in vec4 tint;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outAlbedo;
void main(){
    vec4 a=texture(gtexture,uv)*tint;
    if(a.a<0.004) discard;
    outAlbedo=a;
}
