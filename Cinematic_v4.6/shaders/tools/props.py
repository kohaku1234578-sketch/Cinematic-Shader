from pathlib import Path
import re
p=Path('block.properties');s=p.read_text()
s=re.sub(r"(?m)^block\.10007=.*\n","block.10007=minecraft:fire minecraft:soul_fire minecraft:magma_block minecraft:redstone_torch:lit=true minecraft:redstone_wall_torch:lit=true minecraft:glow_lichen\n",s)
s=s.replace("# 10007 light-emitting blocks","# 10007 weak glowing blocks (fire, magma, redstone torch, glow lichen)\n# 10050 point / area light sources -> flag for the screen-space point-light extraction\n#       (lava keeps 10008 for its own glow but is a light source for the extraction too)\n# 10007-old")
s+="block.10050=minecraft:torch minecraft:wall_torch minecraft:soul_torch minecraft:soul_wall_torch minecraft:lantern minecraft:soul_lantern minecraft:glowstone minecraft:sea_lantern minecraft:shroomlight minecraft:jack_o_lantern minecraft:redstone_lamp:lit=true minecraft:campfire:lit=true minecraft:soul_campfire:lit=true minecraft:end_rod minecraft:beacon minecraft:ochre_froglight minecraft:verdant_froglight minecraft:pearlescent_froglight\n"
p.write_text(s)
p=Path('tools/gen_props.py');s=p.read_text()
for a,b in [("program.composite1.enabled=SSGI\nprogram.composite4.enabled=DOF\nprogram.composite5.enabled=MOTION_BLUR",
 "# composite / composite1 = screen-space point-light extraction (light list in colortex14)\nprogram.composite.enabled=BLOCK_LIGHT_SHADOWS\nprogram.composite1.enabled=BLOCK_LIGHT_SHADOWS\nprogram.composite3.enabled=SSGI\nprogram.composite6.enabled=DOF\nprogram.composite7.enabled=MOTION_BLUR"),
 ("'BLOCK_LIGHT_SHADOWS':[0,0,1,1,1,1,1],","'BLOCK_LIGHT_SHADOWS':[0,0,1,1,1,1,1],'MAX_POINT_LIGHTS':[1,1,2,4,4,6,8],"),
 ("BLOCK_LIGHT_SHADOWS BLOCK_SHADOW_STEPS","BLOCK_LIGHT_SHADOWS MAX_POINT_LIGHTS BLOCK_SHADOW_STEPS"),
 ("v4.1","v4.2")]:
    assert a in s,a[:60]; s=s.replace(a,b)
p.write_text(s)
p=Path('tools/gen_lang.py');s=p.read_text()
add="""'MAX_POINT_LIGHTS':('Point Lights','How many light-source blocks visible on screen (torches, lanterns, glowstone, lava ...) are located in 3D and cast exact light and shadows. Lights not on screen fall back to the smooth vanilla light map.','点光源の数','画面に映っている光源ブロック（松明・ランタン・グロウストーン・溶岩など）のうち、正確な3D位置を求めて光と影を計算する数。画面外の光源はバニラの滑らかな明るさになります。'),
"""
s=s.replace("O={\n","O={\n"+add,1)
s=re.sub(r"(?m)^'BLOCK_LIGHT_SHADOWS':\(.*\),\n","""'BLOCK_LIGHT_SHADOWS':('Point Light Shadows','Light-source blocks visible on screen are located in 3D (screen-space point-light extraction). Each pixel is lit from their exact positions and a shadow ray is cast to each of them. Light through stained glass takes its colour. Not on the first-person hand.','点光源の落ち影','画面に映った光源ブロックの3D位置を求め、その正確な位置から各ピクセルを照らし、影のレイを飛ばします。色付きガラスを通った光はその色になります。一人称の手には適用しません。'),\n""",s)
s=re.sub(r"(?m)^'BLOCK_SHADOW_RANGE':\(.*\),\n","""'BLOCK_SHADOW_RANGE':('Light Shadow Reach','Maximum length (blocks) of a shadow ray towards a light. Occluders near the end of the range cast a fading shadow.','光源影の届く距離','光源へ向かう影のレイの最大の長さ（ブロック）。遠い遮蔽物ほど影は薄くなります。'),\n""",s)
s=s.replace("v4.1","v4.2")
p.write_text(s)
print("ok")
