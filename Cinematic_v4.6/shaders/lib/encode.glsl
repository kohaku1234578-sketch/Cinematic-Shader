#ifndef CINE_ENCODE_GLSL
#define CINE_ENCODE_GLSL
// Octahedral unit-vector encoding (2 floats). Frees a channel in colortex4.
vec2 octEncode(vec3 n){
    n/=abs(n.x)+abs(n.y)+abs(n.z);
    vec2 p=n.xy;
    if(n.z<0.0){
        vec2 s=vec2(p.x>=0.0?1.0:-1.0,p.y>=0.0?1.0:-1.0);
        p=(1.0-abs(p.yx))*s;
    }
    return p;
}
vec3 octDecode(vec2 p){
    vec3 n=vec3(p,1.0-abs(p.x)-abs(p.y));
    if(n.z<0.0){
        vec2 s=vec2(n.x>=0.0?1.0:-1.0,n.y>=0.0?1.0:-1.0);
        n.xy=(1.0-abs(n.yx))*s;
    }
    return normalize(n);
}
// colortex2 (G-buffer normals, v3.5): rg = detail normal (normal map / auto bump), ba = smooth geometric
// (vertex) normal, both view space, octahedral, stored *0.5+0.5.
vec4 gbEncodeNormals(vec3 detail,vec3 geo){
    return vec4(octEncode(detail)*0.5+0.5,octEncode(geo)*0.5+0.5);
}
vec3 gbDetailNormal(vec4 t){return octDecode(t.rg*2.0-1.0);}
vec3 gbGeoNormal(vec4 t){return octDecode(t.ba*2.0-1.0);}
// colortex5.a: kind of translucent surface stored by gbuffers_water
#define KIND_NONE 0
#define KIND_GLASS 1
#define KIND_STAINED 2
#define KIND_ICE 3
#define KIND_WATER 4
#endif
