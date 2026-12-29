from pathlib import Path
p=Path('/mnt/data/Cinematic_v36/shaders/block.properties');s=p.read_text()
s=s.replace("# 10017 gold | 10018 copper | 10019 netherite | 10020 emerald","# 10017 gold | 10018 copper | 10019 netherite | 10020 emerald\n# 10021 doors | 10022 trapdoors  -> light-tight in the shadow map, no glow / SSS / bounce light")
s+="block.10021=minecraft:oak_door minecraft:spruce_door minecraft:birch_door minecraft:jungle_door minecraft:acacia_door minecraft:dark_oak_door minecraft:mangrove_door minecraft:cherry_door minecraft:bamboo_door minecraft:crimson_door minecraft:warped_door minecraft:iron_door\n"
s+="block.10022=minecraft:oak_trapdoor minecraft:spruce_trapdoor minecraft:birch_trapdoor minecraft:jungle_trapdoor minecraft:acacia_trapdoor minecraft:dark_oak_trapdoor minecraft:mangrove_trapdoor minecraft:cherry_trapdoor minecraft:bamboo_trapdoor minecraft:crimson_trapdoor minecraft:warped_trapdoor minecraft:iron_trapdoor\n"
p.write_text(s)
p=Path('/mnt/data/tools/gen_props.py');s=p.read_text()
for a,b in [("'GODRAY_SAMPLES':[6,6,8,8,12,16,24],","'GODRAY_SAMPLES':[6,6,8,8,12,16,24],\n'BLOCK_LIGHT_SHADOWS':[0,0,1,1,1,1,1],'BLOCK_SHADOW_STEPS':[16,16,16,32,48,96,128],"),
 ("HANDHELD_LIGHT HANDHELD_RANGE MICRO_SHADOWS","BLOCK_LIGHT_SHADOWS BLOCK_SHADOW_STEPS BLOCK_SHADOW_STRENGTH BLOCK_SHADOW_DISTANCE BLOCK_SHADOW_SOFTNESS <empty> HANDHELD_LIGHT HANDHELD_RANGE MICRO_SHADOWS"),
 ("FOG_DENSITY CAVE_MIN_LIGHT sunPathRotation","FOG_DENSITY CAVE_MIN_LIGHT DOOR_LIGHTPROOF sunPathRotation"),("v3.5","v3.6")]:
    assert a in s,a; s=s.replace(a,b)
p.write_text(s)
p=Path('/mnt/data/tools/gen_lang.py');s=p.read_text()
add="""'BLOCK_LIGHT_SHADOWS':('Block Light Shadows','Deep drop shadows from torches, lanterns, glowstone and lava, ray-marched through the depth buffer towards a smooth light-direction field (no triangle artefacts). Light through stained glass takes its colour. Not applied to the first-person hand.','光源からの落ち影','松明・ランタン・グロウストーン・溶岩からの深い落ち影。滑らかな光の向きの場に向けて深度バッファをレイマーチします（三角形の影は出ません）。色付きガラスを通った光はその色になります。一人称の手には適用しません。'),
'BLOCK_SHADOW_STEPS':('Light Shadow Steps','Ray-march steps per shadow ray (128 = Extreme).','光源影のステップ数','影レイ1本あたりのステップ数（128がExtreme）。'),
'BLOCK_SHADOW_STRENGTH':('Light Shadow Darkness','How dark the block-light shadows are.','光源影の濃さ','光源の影の濃さ。'),
'BLOCK_SHADOW_DISTANCE':('Light Shadow Distance','Shadows are traced up to this distance.','光源影の描画距離','この距離まで光源の影を計算します。'),
'BLOCK_SHADOW_SOFTNESS':('Light Shadow Softness','Size of the light: soft edges growing with distance.','光源影の柔らかさ','光源の大きさ。距離に応じて縁が柔らかくなります。'),
'DOOR_LIGHTPROOF':('Light-Tight Doors','Doors and trapdoors block sunlight completely (also through their window holes), do not glow and pass no bounce light. Minecraft itself lets block light and sky light values pass through doors; a shader cannot change those values.','ドアの完全遮光','ドア・トラップドアは窓の穴も含めて日光を完全に遮り、発光や照り返しもしません。マイクラ本体の明るさの値はドアを通り抜けるため、その値自体はシェーダーで変更できません。'),
"""
s=s.replace("O={\n","O={\n"+add,1)
for a,b in [("'GIANT_SUN_SCALE':('Giant Star Scale','How many times larger than the normal sun. 40 = star and rings cover a large part of the sky.','巨大恒星の倍率','通常の太陽の何倍にするか。40で空の大部分を覆います。'),",
"'GIANT_SUN_SCALE':('Giant Star Scale','Size of the star. 10 = about the size of the normal Minecraft sun; 40 = covers a large part of the sky.','巨大恒星の倍率','恒星の大きさ。10で通常のマイクラの太陽くらい、40で空の大部分を覆います。'),"),
("'HANDHELD_LIGHT':('Handheld Light','A held torch lights the surroundings smoothly (no shadows).','手持ち光源','手に持った松明で周囲を滑らかに照らします（影なし）。'),",
"'HANDHELD_LIGHT':('Handheld Light','A held torch lights the surroundings smoothly (no shadows; coloured by stained glass).','手持ち光源','手に持った松明で周囲を滑らかに照らします（影なし、色付きガラスでは色が付きます）。'),"),("v3.5","v3.6")]:
    assert a in s,a[:50]; s=s.replace(a,b)
p.write_text(s)
print("ok")
