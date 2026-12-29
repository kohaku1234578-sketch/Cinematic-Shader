#version 330 compatibility
#include "/lib/settings.glsl"
#include "/lib/noise.glsl"
#include "/lib/water.glsl"

in vec4 mc_Entity;
in vec2 mc_midTexCoord;

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;
uniform float frameTimeCounter;

out vec2 uv;
out vec2 lm;
out vec4 tint;
out vec3 normalEye;
out vec3 normalWorld;
out vec3 worldPos;
out vec2 texMid;
out vec2 texHalf;
flat out int isWater;
flat out int blockId;

void main(){
    uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;
    lm=(gl_TextureMatrix[1]*gl_MultiTexCoord1).xy;
    tint=gl_Color;
    normalEye=normalize(gl_NormalMatrix*gl_Normal);
    normalWorld=normalize(mat3(gbufferModelViewInverse)*normalEye);
    blockId=int(mc_Entity.x+0.5);
    isWater=(blockId==10001)?1:0;
    texMid=(gl_TextureMatrix[0]*vec4(mc_midTexCoord,0.0,1.0)).xy;
    texHalf=abs(uv-texMid);

    vec4 viewPos=gl_ModelViewMatrix*gl_Vertex;
    vec3 rel=(gbufferModelViewInverse*viewPos).xyz;
    worldPos=rel+cameraPosition;

#ifdef WATER_DISPLACEMENT
    // Vertical-only Gerstner displacement on horizontal water faces (shared vertices -> no cracks).
    if(isWater==1&&abs(normalWorld.y)>0.5){
        vec3 n;
        float h=gerstnerHeight(worldPos.xz,frameTimeCounter*WAVE_SPEED,n);
        rel.y+=(h-GW_AMP_SUM*WAVE_HEIGHT*WAVE_SCALE)*0.6;
        worldPos=rel+cameraPosition;
        viewPos=gbufferModelView*vec4(rel,1.0);
    }
#endif
    gl_Position=gl_ProjectionMatrix*viewPos;
}
