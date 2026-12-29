#ifndef CINE_WAVING_GLSL
#define CINE_WAVING_GLSL
// Wind animation for plants. Requires settings.glsl, noise.glsl and the uniforms
// frameTimeCounter, rainStrength. Used by gbuffers_terrain.vsh AND shadow.vsh so the
// shadows move together with the plants.
//   10002 leaves -> 1, 10003 ground plants -> 2, 10004 upper half of tall plants -> 3, 10005 vines -> 4
int waveTypeFromID(int id){
    if(id==10002) return 1;
    if(id==10003) return 2;
    if(id==10004) return 3;
    if(id==10005) return 4;
    return 0;
}
// Smooth wind field in world space. Depends ONLY on the world position, so blocks sharing a
// vertex always move together.
vec3 windField(vec3 wp){
    float t=frameTimeCounter;
    float strength=WAVING_STRENGTH*(1.0+rainStrength*1.5*WAVING_RAIN_BOOST);
    vec2 windDir=normalize(vec2(1.0,0.4));
    float gust=0.25+0.75*vnoise(wp.xz*0.035-windDir*t*0.30);           // slow travelling gusts
    float ph=dot(wp.xz,windDir)*0.55;
    float sway=sin(t*1.55+ph)*0.65+sin(t*2.63+ph*1.7+wp.y*0.6)*0.35;    // main bending motion
    float flutter=sin(t*6.1+dot(wp,vec3(1.3,0.7,1.9)))*0.5
                 +sin(t*8.7+dot(wp,vec3(-1.7,1.1,0.9)))*0.5;             // small fast leaf flutter
    vec3 off;
    off.xz=windDir*(sway*gust)+vec2(flutter,-flutter)*0.25;
    off.y=-abs(sway*gust)*0.12+flutter*0.05;
    return off*strength;
}
vec3 wavingOffset(vec3 wp,int type,bool top){
    if(type==1) return windField(wp)*0.035;
    if(type==2) return top?windField(wp)*0.10:vec3(0.0);
    if(type==3) return windField(wp)*(top?0.14:0.07);
    if(type==4) return windField(wp)*0.03;
    return vec3(0.0);
}
#endif
