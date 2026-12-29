#version 330 compatibility
// v3.7: the outline is NOT written into the lit scene any more (colortex0/1/2/7 untouched).
// It only marks its pixels in colortex11; final.fsh draws it as a dark, semi-transparent line
// AFTER bloom, light flood, depth of field and motion blur, so it can neither glow orange nor be
// smeared into a double / ghost line. Its bloom contribution is therefore exactly 0.
in vec4 tint;
/* RENDERTARGETS: 11 */
layout(location=0) out vec4 outLine;
void main(){
    if(tint.a<0.004) discard;
    outLine=vec4(1.0,0.0,0.0,1.0);     // r = line mask
}
