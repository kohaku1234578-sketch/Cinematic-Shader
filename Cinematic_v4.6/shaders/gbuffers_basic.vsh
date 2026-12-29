#version 330 compatibility
// Untextured geometry - mainly the block selection outline (gbuffers_line falls back to this program).
out vec4 tint;
void main(){
    tint=gl_Color;
    gl_Position=ftransform();
}
