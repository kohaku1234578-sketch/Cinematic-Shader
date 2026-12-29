#version 330 compatibility
// Rain / snow. Light-map is passed on so the drops pick up torch light and sky light.
out vec2 uv;
out vec2 lm;
out vec4 tint;
void main(){
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    lm=clamp(((gl_TextureMatrix[1]*gl_MultiTexCoord1).xy-0.03125)*1.06667,0.0,1.0);
    tint=gl_Color;
    gl_Position=ftransform();
}
