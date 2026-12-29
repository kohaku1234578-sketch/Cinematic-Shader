#version 330 compatibility
// v3.7: the selection outline writes COLOUR ONLY (normal alpha blending into colortex0).
// Before, it also overwrote the light map / normal / material data of the block underneath with
// its own (full-bright) light map, so the line was lit like a torch and bloomed orange.
// Now it keeps the block's data and simply darkens it: a natural thin black line, no bloom.
in vec4 tint;
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 outAlbedo;
void main(){
    if(tint.a<0.004) discard;
    outAlbedo=tint;
}
