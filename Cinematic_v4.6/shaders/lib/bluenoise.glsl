#ifndef CINE_BLUENOISE_GLSL
#define CINE_BLUENOISE_GLSL
// Blue noise from textures/bluenoise.png (void-and-cluster, shipped with the pack), animated with
// the golden ratio so successive frames are decorrelated (for temporal accumulation).
// Needs: uniform sampler2D noisetex; uniform int frameCounter;
float blueNoise(){
    ivec2 sz=textureSize(noisetex,0);
    float b=texelFetch(noisetex,ivec2(gl_FragCoord.xy)%sz,0).r;
    return fract(b+0.61803398875*float(frameCounter%1024));
}
#endif
