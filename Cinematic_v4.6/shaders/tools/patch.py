from pathlib import Path
import re
def rep(path,a,b,cnt=1):
    p=Path(path);s=p.read_text()
    assert s.count(a)==cnt,(path,a[:70],s.count(a))
    p.write_text(s.replace(a,b))
C='composite2.fsh'
s=Path(C).read_text()
# remove the light-map gradient direction (abolished)
a=s.index("// Smooth direction towards nearby block lights (v3.6).")
b=s.index("// Ray-marched block-light shadow + stained-glass tint (v3.6).")
s=s[:a]+s[b:]
# remove old single-light soft shadow wrapper
a=s.index("vec3 blockLightShadow(vec3 p,vec3 ng,vec3 Lpos){")
b=s.index("    return vis;\n}\n",a)+len("    return vis;\n}\n")
s=s[:a]+r'''// ---- v4.2: screen-space point lights ----
// composite / composite1 extract the visible light-source blocks into colortex14 (row 0, one texel
// per light: exact view-space centre + pixel weight). For every pixel each light contributes with
// its EXACT direction and distance; a ray is cast from the pixel to the light centre through the
// depth buffer for the drop shadow. Brightness itself still comes from the vanilla light map,
// the point lights only distribute it (direction + shadow), so nothing gets darker or brighter
// than vanilla where no light is visible on screen.
float pointLightWindow(float dist){
    // inverse-square-like falloff that reaches 0 at the vanilla light range (~15 blocks)
    float x=clamp(1.0-dist/15.0,0.0,1.0);
    return x*x/(1.0+dist*dist*0.08);
}
vec3 pointLightRay(vec3 p,vec3 ng,vec3 Lpos,float jit){
    vec3 o=p+ng*0.05;
    int st=max(BLOCK_SHADOW_STEPS/2,16);
    vec3 vis=marchBlockLight(o,ng,Lpos,st,jit,true);
#if BLOCK_SHADOW_STEPS>=32
    if(BLOCK_SHADOW_SOFTNESS>0.0){
        // two rays to opposite edges of the light: soft penumbra growing with distance
        vec3 dl=normalize(Lpos-p);
        vec3 t1=normalize(cross(dl,abs(dl.y)<0.9?vec3(0.0,1.0,0.0):vec3(1.0,0.0,0.0)));
        vec3 t2=cross(dl,t1);
        float a=jit*6.2831853;
        vec3 off=(t1*cos(a)+t2*sin(a))*0.25*BLOCK_SHADOW_SOFTNESS;
        int s2=max(BLOCK_SHADOW_STEPS/3,12);
        vis=(vis*2.0+marchBlockLight(o,ng,Lpos+off,s2,fract(jit+0.5),true)
                    +marchBlockLight(o,ng,Lpos-off,s2,fract(jit+0.25),true))*0.25;
    }
#endif
    return vis;
}
// Returns the shading factor for the vanilla block light (1 = unchanged). Outputs the dominant
// light direction (for relief / mob shading), the stained-glass tint and how well the visible
// lights explain the light-map value at this pixel (coverage, 0 = fall back to plain light map).
float pointLightShade(vec3 p,vec3 ng,float blockL,bool doShadow,out vec3 domDir,out vec3 tint,out float coverage){
    domDir=ng;tint=vec3(1.0);coverage=0.0;
    float acc=0.0,wsum=0.0,predMax=0.0;
    vec3 dsum=vec3(0.0),tsum=vec3(0.0);
    float jit=ign(gl_FragCoord.xy);
    for(int i=0;i<8;i++){
        if(i>=MAX_POINT_LIGHTS) break;
        vec4 L=texelFetch(colortex14,ivec2(i,0),0);
        if(L.w<=0.0) continue;
        vec3 v=L.xyz-p;
        float dist=length(v);
        if(dist>15.0||dist<1e-3) continue;
        vec3 dir=v/dist;
        float w=pointLightWindow(dist);
        // vanilla light level this light alone would give here (torch 14, lantern/glowstone 15)
        predMax=max(predMax,clamp((14.5-dist*1.15)/15.0,0.0,1.0));
        float ndl=max(dot(ng,dir),0.0);
        vec3 vis=vec3(1.0);
        if(doShadow&&ndl>0.0) vis=pointLightRay(p,ng,L.xyz,fract(jit+float(i)*0.618));
        float visL=dot(vis,vec3(0.2126,0.7152,0.0722));
        acc+=w*ndl*visL;
        wsum+=w;
        dsum+=dir*w*(0.2+ndl*visL);
        tsum+=vis*w*ndl;
    }
    if(wsum<=1e-5) return 1.0;
    // coverage: do the visible lights account for the light map here?
    coverage=smoothstep(0.55,0.90,predMax/max(blockL,0.03));
    domDir=normalize(dsum+ng*1e-3);
    float tL=dot(tsum,vec3(0.2126,0.7152,0.0722));
    if(tL>1e-4) tint=tsum/tL;
    return acc/wsum;                                              // 0 = facing away / shadowed, 1 = fully lit
}
'''+s[b:]
Path(C).write_text(s)
# light sources never occlude; slower far fade
rep(C,"        if(occlude&&s1<1.0&&mS!=MAT_EMISSIVE&&mS!=MAT_LAVA){","        if(occlude&&s1<1.0&&mS!=MAT_EMISSIVE&&mS!=MAT_LAVA&&mS!=MAT_LIGHTSRC){")
rep(C,"    float range=occlude?min(len*0.92,BLOCK_SHADOW_RANGE):len*0.92;  // stop before the light block",
      "    float range=occlude?min(len-0.55,BLOCK_SHADOW_RANGE):len*0.92;  // stop half a block before the light centre\n    if(range<=0.05) return trans;")
rep(C,"                float fade=1.0-smoothstep(range*0.45,range,t);      // far occluders: weaker shadow",
      "                float fade=1.0-smoothstep(BLOCK_SHADOW_RANGE*0.6,BLOCK_SHADOW_RANGE,t);   // far occluders: weaker shadow")
rep(C,"#define MAT_EMISSIVE 6\n","#define MAT_EMISSIVE 6\n#define MAT_LIGHTSRC 12\n")
rep(C,"uniform sampler2D colortex9;\n","uniform sampler2D colortex9;\nuniform sampler2D colortex14;\n") if "uniform sampler2D colortex9;" in s else None
s=Path(C).read_text()
if "uniform sampler2D colortex14;" not in s:
    s=s.replace("uniform sampler2D colortex7;\n","uniform sampler2D colortex7;\nuniform sampler2D colortex14;\n",1)
    Path(C).write_text(s)
# formats
rep(C,"const int colortex11Format = RGBA8;","const int colortex11Format = RGBA8;\nconst int colortex9Format = RGBA16F;\nconst int colortex14Format = RGBA16F;\nconst vec4 colortex9ClearColor = vec4(0.0,0.0,0.0,0.0);\nconst vec4 colortex14ClearColor = vec4(0.0,0.0,0.0,0.0);")
# lighting assembly
old_a=s=Path(C).read_text()
a=s.index("    // ---- v3.6: block-light direction, ray-marched drop shadows, glass tint, relief (not the hand) ----")
b=s.index("        if(isEntity){",a)
s=s[:a]+'''    // ---- v4.2: block light from the extracted screen-space point lights ----
    float blShade=1.0;
    vec3 blTint=vec3(1.0);
    bool isLightBlock=(mat==MAT_LIGHTSRC||mat==MAT_LAVA||mat==MAT_EMISSIVE);
    if(!isHand&&!isLightBlock&&blI>0.003&&length(eye)<64.0){
        vec3 Lb=ng;
        float camDist=length(eye);
        bool doShadow=false;
#ifdef BLOCK_LIGHT_SHADOWS
        doShadow=camDist<BLOCK_SHADOW_DISTANCE;
#endif
        vec3 tintP;float coverage;
        float ratio=pointLightShade(eye,ng,blockL,doShadow,Lb,tintP,coverage);
        // faces towards the light: full; away / shadowed: down to the floor value
        float floorB=mix(BLOCK_SHADOW_FLOOR,max(BLOCK_SHADOW_FLOOR,0.60),nearLift);   // lifted near the camera
        float fadeD=(1.0-smoothstep(BLOCK_SHADOW_DISTANCE*0.7,BLOCK_SHADOW_DISTANCE,camDist))*BLOCK_SHADOW_STRENGTH;
        float shadeP=mix(floorB,1.15,smoothstep(0.0,1.0,ratio));
        float k=coverage*clamp(fadeD,0.0,1.0);
        blShade=mix(1.0,shadeP,k);                               // no light on screen -> plain light map
        blTint=mix(vec3(1.0),tintP,k);
'''+s[b:]
Path(C).write_text(s)
rep(C,"    if(mat==MAT_EMISSIVE) emis=smoothstep(0.50,0.85,max(raw.r,max(raw.g,raw.b)));","    if(mat==MAT_EMISSIVE||mat==MAT_LIGHTSRC) emis=smoothstep(0.50,0.85,max(raw.r,max(raw.g,raw.b)));")
# gbuffers
G='lib/gbuffers.glsl'
rep(G,"#define MAT_EMISSIVE 6\n","#define MAT_EMISSIVE 6\n#define MAT_LIGHTSRC 12\n")
rep(G,"    if(id==10007) matID=MAT_EMISSIVE;","    if(id==10007) matID=MAT_EMISSIVE;\n    if(id==10050) matID=MAT_LIGHTSRC;                              // point / area light sources (flag for light extraction)")
rep(G,"matID==MAT_EMISSIVE||matID==MAT_LAVA","matID==MAT_EMISSIVE||matID==MAT_LIGHTSRC||matID==MAT_LAVA")
# settings
S='lib/settings.glsl'
rep(S,"#define BLOCK_SHADOW_RANGE 4.0 // [2.0 3.0 4.0 6.0 8.0]","#define BLOCK_SHADOW_RANGE 12.0 // [4.0 6.0 8.0 12.0 16.0]\n#define MAX_POINT_LIGHTS 4 // [1 2 4 6 8]")
print("patched")
