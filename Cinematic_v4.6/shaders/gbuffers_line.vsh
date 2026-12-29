#version 330 compatibility
// Block selection outline, leads, fishing lines (Iris). The line geometry itself is handled by Iris.
out vec4 tint;
void main(){
    tint=gl_Color;
    gl_Position=ftransform();
}
