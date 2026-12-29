import re,sys
from pathlib import Path
root=Path(sys.argv[1]); st=(root/'lib/settings.glsl').read_text()
opts={}
for m in re.finditer(r'(?m)^(//)?#define[ \t]+(\w+)(?:[ \t]+([^\s/]\S*))?[ \t]*(?://[ \t]*\[([^\]]*)\])?',st):
    name,val,vals=m.group(2),m.group(3),m.group(4)
    opts[name]=('bool',not m.group(1)) if val is None else ('val',val,vals.split() if vals else None)
for m in re.finditer(r'const\s+\w+\s+(\w+)\s*=\s*([^;]+);\s*//\s*\[([^\]]*)\]',st):
    opts[m.group(1)]=('val',m.group(2).strip(),m.group(3).split())
names=['POTATO','VERY_LOW','LOW','MEDIUM','HIGH','ULTRA','EXTREME']
table={
'VOLUMETRIC_CLOUDS':[0,1,1,1,1,1,1],'CLOUD_QUALITY':[1,1,2,3,4,5,6],
'shadowMapResolution':[1024,1024,2048,2048,3072,4096,6144],'SHADOW_SAMPLES':[4,4,8,16,16,24,32],
'SSGI':[0,0,0,1,1,1,1],'SSGI_SAMPLES':[4,4,4,4,8,12,16],'SSR_STEPS':[12,12,16,24,24,32,48],

'VOLUMETRIC_LIGHT':[0,0,1,1,1,1,1],'VL_SAMPLES':[6,6,8,8,12,16,24],'SUN_SHAFT_SAMPLES':[12,12,16,16,24,32,32],
'DOF':[0,0,0,1,1,1,1],'DOF_SAMPLES':[16,16,24,32,48,64,96],'MOTION_BLUR':[0,0,0,1,1,1,1],
'GTAO_SLICES':[2,2,3,3,4,6,8],'GTAO_STEPS':[4,4,6,6,8,12,16],'GODRAY_SAMPLES':[6,6,8,8,12,16,24],
'BLOCK_LIGHT_SHADOWS':[0,0,1,1,1,1,1],'MAX_POINT_LIGHTS':[1,1,2,4,4,6,8],'LIGHT_CACHE_SIZE':[8,8,8,16,24,32,32],'PSEUDO_LIGHTS':[0,0,0,1,1,1,1],'BLOCK_SHADOW_STEPS':[16,16,16,32,48,96,128],
}
prof=[]
for i,pn in enumerate(names):
    toks=[]
    for k,v in table.items():
        o=opts[k]
        if o[0]=='bool': toks.append(k if v[i] else '!'+k)
        else: assert str(v[i]) in o[2],(k,v[i]); toks.append(f'{k}:{v[i]}')
    prof.append(f'profile.{pn}='+' '.join(toks))
hi=names.index('HIGH')
for k,v in table.items():
    o=opts[k]
    assert (o[1]==bool(v[hi])) if o[0]=='bool' else (o[1]==str(v[hi])),('default!=HIGH',k)
screens={
'SKY':'RAYLEIGH_STRENGTH MIE_STRENGTH HAZE_STRENGTH SUN_SIZE SUN_BRIGHTNESS TWILIGHT_STRENGTH MORNING_MIST MOON_BRIGHTNESS',
'CELESTIAL':'GIANT_SUN GIANT_SUN_SCALE SUN_RINGS CORONA_STRENGTH <empty> <empty> BLACK_HOLE BLACK_HOLE_SIZE BLACK_HOLE_BRIGHTNESS BH_DOPPLER BH_LENSING',
'NIGHT':'STAR_BRIGHTNESS STAR_DENSITY BRIGHT_STAR_AMOUNT STAR_COLOR_VARIATION STAR_SPIKES STAR_SPIKE_LENGTH STAR_TWINKLE_ON STAR_TWINKLE STAR_HORIZON_FADE <empty> MILKY_WAY_STRENGTH MILKY_WAY_DUST MILKY_WAY_ANGLE NIGHT_HORIZON_GLOW',
'CLOUDS':'VOLUMETRIC_CLOUDS CLOUD_QUALITY CLOUD_TAA CLOUD_TAA_BLEND CLOUD_COVERAGE CLOUD_DENSITY CLOUD_ALTITUDE CLOUD_THICKNESS CLOUD_SPEED CLOUD_INSIDE_FOG CLOUD_SHADOWS CLOUD_SHADOW_STRENGTH CLOUD_REFLECTIONS',
'SHAFTS':'SUN_SHAFTS SUN_SHAFT_SAMPLES <empty> <empty> VOLUMETRIC_LIGHT VL_STRENGTH VL_SAMPLES',
'WEATHER':'RAIN_FOG RAIN_DESATURATION RAIN_OPACITY <empty> PUDDLES PUDDLE_AMOUNT WET_DARKENING WET_LIGHT_REFLECTION WAVING_RAIN_BOOST',
'LIGHTING':'SUNLIGHT_STRENGTH MOONLIGHT_STRENGTH SKYLIGHT_STRENGTH SHADOW_BLUE_TINT FOG_DENSITY CAVE_MIN_LIGHT CAVE_FOG_DENSITY DOOR_LIGHTPROOF sunPathRotation',
'LIGHTS':'BLOCKLIGHT_STRENGTH BLOCKLIGHT_TEMP BLOCKLIGHT_CURVE EMISSIVE_STRENGTH BLOCK_LIGHT_SHADOWS MAX_POINT_LIGHTS LIGHT_MEMORY LIGHT_CACHE_SIZE LIGHT_MEMORY_RANGE PSEUDO_LIGHTS PSEUDO_LIGHT_STRENGTH BLOCK_SHADOW_STEPS BLOCK_SHADOW_STRENGTH BLOCK_SHADOW_DISTANCE BLOCK_SHADOW_SOFTNESS BLOCK_SHADOW_FLOOR BLOCK_SHADOW_RANGE BLOCK_SHADOW_MIN_HEIGHT <empty> HANDHELD_LIGHT HANDHELD_RANGE MICRO_SHADOWS ENTITY_SHADING <empty> <empty> SSGI SSGI_STRENGTH SSGI_SAMPLES SSGI_RADIUS SSS SSS_STRENGTH',
'SHADOWS':'SHADOWS_ENABLED COLORED_SHADOWS shadowMapResolution shadowDistance SHADOW_DISTORTION SHADOW_SOFTNESS SHADOW_SAMPLES SHADOW_BIAS',
'AO':'SSAO_ENABLED <empty> GTAO_SLICES GTAO_STEPS SSAO_STRENGTH SSAO_RADIUS SSAO_FADE_DISTANCE',
'WATER':'WATER_DISPLACEMENT <empty> WAVE_HEIGHT WAVE_SPEED WAVE_SCALE RIPPLE_STRENGTH RIPPLE_OCTAVES <empty> WATER_SSR SSR_STEPS SSR_REFINE REFLECTION_STRENGTH REFRACTION_STRENGTH WATER_SPECULAR WATER_DISPERSION WATER_ABSORPTION WATER_SCATTERING WATER_TEXTURE_STRENGTH SHORE_FADE_DEPTH WATER_STAR_GLOW MOON_ROAD MOON_ROAD_STRENGTH MOON_ROAD_WIDTH',
'UNDERWATER':'WATER_CAUSTICS <empty> CAUSTICS_STRENGTH CAUSTICS_FOCUS CAUSTICS_SOFTNESS CAUSTICS_CONTRAST UNDERWATER_FOG_DENSITY UNDERWATER_TURBIDITY UNDERWATER_MIE UNDERWATER_MIE_G UNDERWATER_GODRAYS <empty> GODRAY_STRENGTH GODRAY_SAMPLES GODRAY_WIDTH GODRAY_SHIMMER BUBBLES <empty> BUBBLE_COUNT BUBBLE_SIZE',
'CAMERA':'DOF DOF_STRENGTH DOF_FOCAL_LENGTH DOF_FSTOP DOF_MAX_BLUR DOF_SAMPLES <empty> <empty> MOTION_BLUR MOTION_BLUR_STRENGTH MOTION_BLUR_SAMPLES <empty> BLOOM BLOOM_STRENGTH LENS_FLARE LENS_FLARE_STRENGTH',
'MATERIALS':'LABPBR NORMAL_STRENGTH ORE_GLOW ORE_GLOW_STRENGTH <empty> <empty> MATERIAL_REFLECTIONS GLASS_HAZE ICE_SSS <empty> WAVING_PLANTS WAVING_STRENGTH',
'POST':'EXPOSURE EYE_ADAPTATION ADAPTATION_STRENGTH ADAPTATION_SPEED DOOR_GLARE <empty> COLOR_GRADING SATURATION CONTRAST GAMMA VIGNETTE_STRENGTH SELECTION_LINE_OPACITY',
}
main='<profile> LIGHTING_PRESET SUNRISE_INTENSITY SUNSET_INTENSITY SUN_SHAFT_STRENGTH <empty> '+' '.join(f'[{k}]' for k in screens)
used=set(main.split())
for v in screens.values(): used|=set(v.split())
used={u for u in used if not u.startswith(('<','['))}
assert used==set(opts),(set(opts)-used,used-set(opts))
sliders=[k for k,o in opts.items() if o[0]=='val' and k not in('LIGHTING_PRESET','STAR_TWINKLE_ON','NORMAL_STRENGTH','CLOUD_QUALITY')]
out='''# =====================================================================
#  Cinematic shader v4.6 - Iris / OptiFine, Minecraft Java 1.20.1
#  Buffer formats are declared inside a block comment in composite.fsh.
# =====================================================================
clouds=off
sun=false
moon=false
stars=false
vignette=false
oldLighting=false
separateAo=false
shadowTerrain=true
shadowEntities=true
shadowBlockEntities=true
# translucent blocks colour the sunlight (shadowcolor0); visibility uses shadowtex1 (opaque only)
shadowTranslucent=true

# blue noise (void-and-cluster, 64x64) for the cloud / light-shaft jitter
texture.noise=textures/bluenoise.png

# Water / glass store exact data (no blending) in colortex4 / colortex5.
blend.gbuffers_water.colortex4=off
blend.gbuffers_water.colortex5=off
# Data buffers of (possibly blended) entities / hand must be written as-is.
blend.gbuffers_entities.colortex1=off
blend.gbuffers_entities.colortex2=off
blend.gbuffers_entities.colortex7=off
blend.gbuffers_hand.colortex1=off
blend.gbuffers_hand.colortex2=off
blend.gbuffers_hand.colortex7=off
blend.gbuffers_line.colortex11=off
blend.gbuffers_terrain.colortex1=off
blend.gbuffers_terrain.colortex2=off
blend.gbuffers_terrain.colortex7=off
# colortex2 holds two packed normals (alpha is data): never blend it
blend.gbuffers_block.colortex1=off
blend.gbuffers_block.colortex2=off
blend.gbuffers_block.colortex7=off
blend.gbuffers_textured.colortex1=off
blend.gbuffers_textured.colortex2=off
blend.gbuffers_textured.colortex7=off
blend.gbuffers_textured_lit.colortex1=off
blend.gbuffers_textured_lit.colortex2=off
blend.gbuffers_textured_lit.colortex7=off
blend.gbuffers_basic.colortex1=off
blend.gbuffers_basic.colortex2=off
blend.gbuffers_basic.colortex7=off

# Optional passes are skipped entirely when switched off.
# composite / composite1 = screen-space point-light extraction (light list in colortex14)
program.composite.enabled=BLOCK_LIGHT_SHADOWS
program.composite1.enabled=BLOCK_LIGHT_SHADOWS
program.composite3.enabled=SSGI
program.composite6.enabled=DOF
program.composite7.enabled=MOTION_BLUR

# ---------------------------------------------------------------------
# Quality profiles (Potato -> Extreme). The defaults equal "High".
# ---------------------------------------------------------------------
'''+'\n'.join(prof)+f'''

# ---------------------------------------------------------------------
# Option screens
# ---------------------------------------------------------------------
screen={main}
screen.columns=2
'''+'\n'.join(f'screen.{k}={v}' for k,v in screens.items())+f'''

sliders={' '.join(sliders)}
'''
(root/'shaders.properties').write_text(out)
print('options',len(opts),'profiles ok, defaults==HIGH ok')
