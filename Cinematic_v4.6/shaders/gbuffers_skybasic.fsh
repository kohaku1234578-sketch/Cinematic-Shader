#version 330 compatibility
// The vanilla sky, sun, moon and clouds are never written: the whole sky is drawn in composite and
// the volumetric clouds in composite3, only where the depth is exactly 1.0 / in front of the first surface.
/* RENDERTARGETS: 0 */
layout(location=0) out vec4 color;
void main(){
    discard;
}
