shader_type canvas_item;
// Recolours the villager bodies (D-064, D-065). The mask has the same layout
// as the sheet: R = zone * 40 (1 shirt, 2 hair, 3 skin, 4 trousers, 5 keep,
// 6 beard), G = light of the pixel relative to its zone * 128, so shading
// survives the new colour.

uniform sampler2D mask_tex : filter_nearest;
uniform vec3 clothes = vec3(0.39, 0.47, 0.6);
uniform vec3 hair = vec3(0.44, 0.29, 0.22);
uniform vec3 skin = vec3(0.96, 0.75, 0.58);
uniform vec3 pants = vec3(0.17, 0.22, 0.19);
uniform bool beard = true;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec4 m = texture(mask_tex, UV);
	int zone = int(round(m.r * 255.0 / 40.0));
	float light = m.g * 255.0 / 128.0;
	// Outline, eyes, shoes and plain shapes like the shadow keep their colour.
	vec3 col = COLOR.rgb;
	if (zone == 1) {
		col = clothes * light;
	} else if (zone == 2) {
		col = hair * light;
	} else if (zone == 3) {
		col = skin * light;
	} else if (zone == 4) {
		col = pants * light;
	} else if (zone == 6) {
		col = beard ? hair * light : skin * light;
	}
	COLOR = vec4(min(col, vec3(1.0)), COLOR.a);
}
