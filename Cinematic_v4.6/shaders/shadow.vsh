#version 330 compatibility
#include "/lib/settings.glsl"
#include "/lib/distort.glsl"
#include "/lib/noise.glsl"

uniform mat4 shadowModelView;
uniform mat4 shadowModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;
uniform float rainStrength;

#include "/lib/waving.glsl"

in vec4 mc_Entity;
in vec2 mc_midTexCoord;

out vec2 uv;
out vec4 tint;
flat out int sid;

void main(){
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    tint=gl_Color;
    sid=int(mc_Entity.x+0.5);
    vec4 vp=gl_ModelViewMatrix*gl_Vertex;
#ifdef WAVING_PLANTS
    int waveType=waveTypeFromID(sid);
    if(waveType>0){
        vec3 rel=(shadowModelViewInverse*vp).xyz;
        vec2 mid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0.0,1.0)).xy;
        rel+=wavingOffset(rel+cameraPosition,waveType,uv.y<mid.y);
        vp=shadowModelView*vec4(rel,1.0);
    }
#endif
    gl_Position=gl_ProjectionMatrix*vp;
    gl_Position.xy=distortShadow(gl_Position.xy);
}
