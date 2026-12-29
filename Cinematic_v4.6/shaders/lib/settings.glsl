// ===== Cinematic shader settings (edited from the shader options screen) =====
// Defaults = the "High" quality profile (see shaders.properties).

// ---- Presets ----
#define LIGHTING_PRESET 1 // [0 1 2 3 4 5 6]

// ---- Sky / Atmosphere ----
#define RAYLEIGH_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define MIE_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define HAZE_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define SUN_SIZE 1.00 // [0.50 0.75 1.00 1.50 2.00 3.00]
#define SUN_BRIGHTNESS 9.0 // [2.0 4.0 6.0 9.0 12.0 16.0]
#define STAR_BRIGHTNESS 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00]
#define MILKY_WAY_STRENGTH 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define MOON_BRIGHTNESS 1.00 // [0.25 0.50 1.00 1.50 2.00]

// ---- Giant celestial bodies ----
#define GIANT_SUN
#define GIANT_SUN_SCALE 10.0 // [4.0 6.0 8.0 10.0 15.0 20.0 30.0 40.0 50.0 60.0]
#define SUN_RINGS
#define CORONA_STRENGTH 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define BLACK_HOLE
#define BLACK_HOLE_SIZE 2.00 // [1.00 1.50 2.00 3.00 4.00]
#define BLACK_HOLE_BRIGHTNESS 1.00 // [0.25 0.50 1.00 1.50 2.00]
#define BH_LENSING
#define BH_DOPPLER 0.50 // [0.00 0.25 0.50 0.75 1.00]

// ---- Night sky ----
#define STAR_DENSITY 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define BRIGHT_STAR_AMOUNT 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define STAR_SPIKES
#define STAR_SPIKE_LENGTH 1.00 // [0.50 0.75 1.00 1.50 2.00 3.00]
#define STAR_COLOR_VARIATION 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50]
#define STAR_TWINKLE_ON 1 // [0 1]
#define STAR_TWINKLE 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define STAR_HORIZON_FADE 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define MILKY_WAY_DUST 1.00 // [0.00 0.50 0.75 1.00 1.25 1.50]
#define MILKY_WAY_ANGLE 30.0 // [0.0 15.0 30.0 45.0 60.0 75.0]
#define NIGHT_HORIZON_GLOW 1.00 // [0.00 0.50 1.00 1.50 2.00]

// ---- Lighting ----
#define SUNLIGHT_STRENGTH 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define MOONLIGHT_STRENGTH 1.00 // [0.25 0.50 1.00 1.50 2.00]
#define SKYLIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define SHADOW_BLUE_TINT 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define FOG_DENSITY 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00 3.00]

// ---- Shadows ----
#define SHADOWS_ENABLED
#define SHADOW_DISTORTION 0.85 // [0.00 0.50 0.70 0.80 0.85 0.90 0.95]
#define SHADOW_SOFTNESS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define SHADOW_SAMPLES 16 // [4 8 16 24 32]
#define SHADOW_BIAS 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define COLORED_SHADOWS

// ---- Ambient Occlusion ----
#define SSAO_ENABLED
#define SSAO_STRENGTH 1.50 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 2.50 3.00]
#define SSAO_RADIUS 1.25 // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define GTAO_SLICES 4 // [2 3 4 6 8]
#define GTAO_STEPS 8 // [4 6 8 12 16]
#define SSAO_FADE_DISTANCE 64.0 // [32.0 48.0 64.0 96.0 128.0]

// ---- Exposure / Post Processing ----
#define EXPOSURE 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define EYE_ADAPTATION
#define ADAPTATION_STRENGTH 0.65 // [0.00 0.25 0.50 0.65 0.80 1.00]
#define ADAPTATION_SPEED 1.00 // [0.25 0.50 1.00 1.50 2.00 4.00]
#define DOOR_GLARE 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define COLOR_GRADING 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define SATURATION 1.04 // [0.70 0.80 0.90 1.00 1.04 1.10 1.20 1.30]
#define CONTRAST 1.00 // [0.80 0.90 1.00 1.10 1.20 1.30]
#define GAMMA 2.2 // [1.8 2.0 2.2 2.4 2.6]
#define VIGNETTE_STRENGTH 0.12 // [0.00 0.06 0.12 0.20 0.30 0.45]
#define SELECTION_LINE_OPACITY 0.45 // [0.20 0.30 0.45 0.60 0.80 1.00]

// ---- Shadow map (shared by every program) ----
const int shadowMapResolution = 3072; // [1024 2048 3072 4096 6144 8192 9216]
const float shadowDistance = 112.0; // [64.0 96.0 112.0 128.0 160.0 192.0 256.0]
const float sunPathRotation = -40.0; // [-60.0 -50.0 -40.0 -30.0 -20.0 -10.0 0.0 10.0 20.0 30.0 40.0]
const bool shadowHardwareFiltering = false;

// ---- Water surface ----
#define WATER_DISPLACEMENT
#define WAVE_HEIGHT 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define WAVE_SPEED 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define WAVE_SCALE 1.00 // [0.50 0.75 1.00 1.50 2.00 3.00]
#define RIPPLE_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define RIPPLE_OCTAVES 6 // [3 4 5 6 7]

// ---- Water optics ----
#define WATER_SSR
#define SSR_STEPS 24 // [12 16 24 32 48]
#define SSR_REFINE 6 // [0 3 6 8]
#define REFLECTION_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00]
#define REFRACTION_STRENGTH 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00 3.00]
#define WATER_SPECULAR 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00 3.00]
#define WATER_DISPERSION 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define WATER_ABSORPTION 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define WATER_SCATTERING 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00 3.00]
#define SHORE_FADE_DEPTH 0.50 // [0.25 0.50 0.75 1.00 1.50]
#define WATER_STAR_GLOW 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define MOON_ROAD
#define MOON_ROAD_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define MOON_ROAD_WIDTH 0.12 // [0.05 0.08 0.12 0.16 0.20 0.30]
#define WATER_TEXTURE_STRENGTH 0.15 // [0.00 0.05 0.10 0.15 0.20 0.30 0.50]

// ---- Underwater ----
#define WATER_CAUSTICS
#define CAUSTICS_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define CAUSTICS_FOCUS 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define CAUSTICS_SOFTNESS 1.00 // [0.50 0.75 1.00 1.50 2.00 3.00]
#define CAUSTICS_CONTRAST 1.40 // [1.00 1.20 1.40 1.70 2.00]
#define UNDERWATER_FOG_DENSITY 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define UNDERWATER_TURBIDITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define UNDERWATER_MIE 0.60 // [0.00 0.20 0.40 0.60 0.80 1.00]
#define UNDERWATER_MIE_G 0.75 // [0.50 0.60 0.70 0.75 0.80 0.85 0.90]
#define UNDERWATER_GODRAYS
#define GODRAY_STRENGTH 1.00 // [0.00 0.25 0.50 1.00 1.50 2.00 3.00]
#define GODRAY_SAMPLES 12 // [6 8 12 16 24]
#define GODRAY_WIDTH 1.00 // [0.50 0.75 1.00 1.50 2.00 3.00]
#define GODRAY_SHIMMER 1.00 // [0.00 0.50 1.00 1.50 2.00]

// ---- Breath bubbles ----
#define BUBBLES
#define BUBBLE_COUNT 10 // [4 6 8 10 12 16]
#define BUBBLE_SIZE 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]

// ---- Time of day ----
#define TWILIGHT_STRENGTH 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define SUNRISE_INTENSITY 0.70 // [0.25 0.50 0.70 1.00 1.25 1.50]
#define SUNSET_INTENSITY 1.50 // [0.50 1.00 1.25 1.50 2.00 2.50 3.00]
#define MORNING_MIST 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define CAVE_MIN_LIGHT 1.00 // [0.00 0.50 1.00 2.00 4.00]
#define CAVE_FOG_DENSITY 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define DOOR_LIGHTPROOF

// ---- Weather ----
#define RAIN_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define RAIN_DESATURATION 1.00 // [0.00 0.50 1.00 1.50]
#define RAIN_OPACITY 0.35 // [0.10 0.20 0.35 0.50 0.70]
#define PUDDLES
#define PUDDLE_AMOUNT 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00]
#define WET_DARKENING 1.00 // [0.00 0.50 1.00 1.50]
#define WET_LIGHT_REFLECTION 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]

// ---- Volumetric clouds ----
#define VOLUMETRIC_CLOUDS
#define CLOUD_QUALITY 4 // [1 2 3 4 5 6]
#define CLOUD_TAA
#define CLOUD_TAA_BLEND 0.85 // [0.50 0.70 0.80 0.85 0.90 0.95]
#define CLOUD_COVERAGE 0.45 // [0.20 0.30 0.40 0.45 0.50 0.60 0.70]
#define CLOUD_ALTITUDE 190.0 // [128.0 160.0 190.0 220.0 256.0 320.0]
#define CLOUD_THICKNESS 120.0 // [60.0 90.0 120.0 160.0 200.0]
#define CLOUD_DENSITY 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00]
#define CLOUD_SPEED 1.00 // [0.00 0.25 0.50 1.00 2.00 4.00]
#define CLOUD_INSIDE_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define CLOUD_SHADOWS
#define CLOUD_SHADOW_STRENGTH 0.75 // [0.25 0.50 0.75 1.00]
#define CLOUD_REFLECTIONS

// ---- Light shafts (air) ----
#define VOLUMETRIC_LIGHT
#define VL_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define VL_SAMPLES 12 // [6 8 12 16 24]
#define SUN_SHAFTS
#define SUN_SHAFT_STRENGTH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00 4.00]
#define SUN_SHAFT_SAMPLES 24 // [12 16 24 32]

// ---- Lights ----
#define BLOCKLIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define BLOCKLIGHT_TEMP 2900 // [2500 2700 2900 3200 3500 4000]
#define BLOCKLIGHT_CURVE 2.20 // [1.60 1.80 2.00 2.20 2.60 3.00]
#define BLOCK_LIGHT_SHADOWS
#define BLOCK_SHADOW_STEPS 48 // [16 24 32 48 64 96 128]
#define BLOCK_SHADOW_STRENGTH 1.00 // [0.25 0.50 0.75 1.00]
#define BLOCK_SHADOW_DISTANCE 48.0 // [24.0 32.0 48.0 64.0 96.0]
#define BLOCK_SHADOW_SOFTNESS 1.50 // [0.00 0.50 1.00 1.50 2.00 3.00]
#define BLOCK_SHADOW_FLOOR 0.25 // [0.04 0.10 0.15 0.25 0.35 0.50]
#define BLOCK_SHADOW_RANGE 12.0 // [4.0 6.0 8.0 12.0 16.0]
#define MAX_POINT_LIGHTS 4 // [1 2 4 6 8]
#define LIGHT_MEMORY
#define LIGHT_CACHE_SIZE 24 // [8 16 24 32]
#define LIGHT_MEMORY_RANGE 40 // [16 24 32 40 48]
#define PSEUDO_LIGHTS
#define PSEUDO_LIGHT_STRENGTH 0.80 // [0.25 0.50 0.80 1.00]
#define BLOCK_SHADOW_MIN_HEIGHT 0.12 // [0.06 0.12 0.20 0.30]
#define HANDHELD_LIGHT
#define HANDHELD_RANGE 1.00 // [0.50 0.75 1.00 1.25 1.50]
#define EMISSIVE_STRENGTH 1.00 // [0.25 0.50 1.00 1.50 2.00 3.00]
#define MICRO_SHADOWS
#define ENTITY_SHADING 1.00 // [0.00 0.50 0.75 1.00 1.25 1.50]
#define SSGI
#define SSGI_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define SSGI_SAMPLES 8 // [4 6 8 12 16]
#define SSGI_RADIUS 3.00 // [1.00 2.00 3.00 4.00 6.00]
#define SSS
#define SSS_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00]

// ---- Camera ----
#define BLOOM
#define BLOOM_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00]
#define LENS_FLARE
#define LENS_FLARE_STRENGTH 1.00 // [0.25 0.50 1.00 1.50 2.00]
#define DOF
#define DOF_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define DOF_FOCAL_LENGTH 24 // [14 18 24 28 35 50 85]
#define DOF_FSTOP 2.8 // [1.4 2.0 2.8 4.0 5.6 8.0]
#define DOF_MAX_BLUR 32.0 // [16.0 24.0 32.0 48.0 64.0]
#define DOF_SAMPLES 48 // [16 24 32 48 64 96]
#define MOTION_BLUR
#define MOTION_BLUR_STRENGTH 0.50 // [0.25 0.50 0.75 1.00 1.50]
#define MOTION_BLUR_SAMPLES 8 // [4 6 8 12 16]

// ---- Materials ----
#define LABPBR
#define NORMAL_STRENGTH 0 // [0 1 2 3 4]
#define ORE_GLOW
#define ORE_GLOW_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define MATERIAL_REFLECTIONS
#define GLASS_HAZE 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define ICE_SSS 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define WAVING_PLANTS
#define WAVING_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00]
#define WAVING_RAIN_BOOST 1.00 // [0.00 0.50 1.00 1.50 2.00]
