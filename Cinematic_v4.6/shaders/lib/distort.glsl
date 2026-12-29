// Shadow distortion shared by shadow.vsh and composite.fsh. Must stay identical in both.
vec2 distortShadow(vec2 p){
    float f=length(p)*SHADOW_DISTORTION+(1.0-SHADOW_DISTORTION);
    return p/max(f,1e-4);
}
float shadowDistortFactor(vec2 p){
    return length(p)*SHADOW_DISTORTION+(1.0-SHADOW_DISTORTION);
}
