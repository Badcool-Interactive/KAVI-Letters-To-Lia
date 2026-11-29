shader_type canvas_item;
// One layer of land: an organic ridge line (fbm), optional pine forest along
// it, a soft gradient inside, a rim of moonlight along the edge facing the
// moon, and aerial haze by depth. Anti-aliased in world space.
#include "res://shaders/story/common.gdshaderinc"

uniform float base_y = 700.0;
uniform float amp = 60.0;
uniform float freq = 0.0016;
uniform float seed = 0.0;
uniform vec3 c_top : source_color = vec3(0.10, 0.12, 0.22);
uniform vec3 c_bot : source_color = vec3(0.05, 0.06, 0.12);
uniform vec3 c_fog : source_color = vec3(0.30, 0.30, 0.50);
uniform float fog_k = 0.3;
uniform vec3 c_rim : source_color = vec3(0.75, 0.80, 1.0);
uniform float rim_k = 0.6;
uniform vec2 moon = vec2(1180.0, 250.0);
uniform float trees_k = 0.0;       // 0 none .. 1 dense pines
uniform float tree_h = 70.0;
uniform float tree_w = 26.0;
// a hill bump (for a home): centre x, half width, height
uniform vec3 bump = vec3(0.0, 1.0, 0.0);
uniform vec3 bump2 = vec3(0.0, 1.0, 0.0);

float ridge(float x) {
	float y = base_y - amp * (fbm(vec2(x * freq + seed, seed * 3.1)) - 0.5) * 2.0;
	y -= amp * 0.18 * (vnoise(vec2(x * freq * 9.0 + seed, 1.0)) - 0.5);
	float b = clamp(1.0 - pow((x - bump.x) / bump.y, 2.0), 0.0, 1.0);
	y -= bump.z * b * b * (3.0 - 2.0 * b);
	float b2 = clamp(1.0 - pow((x - bump2.x) / bump2.y, 2.0), 0.0, 1.0);
	y -= bump2.z * b2 * b2 * (3.0 - 2.0 * b2);
	return y;
}

// Top of the forest at x (pines with jagged tiers), or a large value if none.
float forest(float x, float ground) {
	if (trees_k <= 0.0) return 1e6;
	float best = 1e6;
	for (int k = -1; k <= 1; k++) {
		float cell = floor(x / tree_w) + float(k);
		float h = hash1(vec2(cell, seed));
		if (h > trees_k) continue;
		float cx = (cell + 0.5 + (hash1(vec2(cell, seed + 1.0)) - 0.5) * 0.6) * tree_w;
		float th = tree_h * (0.55 + 0.6 * hash1(vec2(cell, seed + 2.0)));
		float gy = ridge(cx) + 4.0;
		float dx = abs(x - cx);
		// tiered pine: a cone with saw-tooth branch tiers
		float rel = dx / (tree_w * 0.62);
		float tier = fract((rel * th) / (th * 0.22)) * 0.16;
		float top = gy - th + rel * th * (0.92 + tier);
		if (dx < tree_w * 0.62) best = min(best, top);
	}
	return best;
}

void fragment() {
	vec2 w = world_at(SCREEN_UV);
	float g = ridge(w.x);
	float f = forest(w.x, g);
	float surf = min(g, f);
	float aa = px_world() * 1.4;
	float inside = smoothstep(surf - aa, surf + aa, w.y);
	if (inside <= 0.0) discard;
	float dy = w.y - surf;
	vec3 col = mix(c_top, c_bot, smoothstep(0.0, 260.0, dy));
	// organic texture: faint fbm mottling so the land never looks flat
	col *= 0.92 + 0.16 * fbm(w * 0.012 + seed);
	// moonlight rim along the edge, stronger on slopes facing the moon
	float slope = ridge(w.x + 6.0) - ridge(w.x - 6.0);
	float facing = clamp(0.5 - sign(moon.x - w.x) * slope * 0.05, 0.0, 1.0);
	float near_moon = exp(-abs(w.x - moon.x) / 900.0);
	col += c_rim * rim_k * exp(-dy / 5.0) * (0.35 + 0.65 * facing) * (0.4 + 0.6 * near_moon);
	// aerial haze, thicker low down
	float haze = clamp(fog_k + 0.18 * smoothstep(0.0, 300.0, dy) * fog_k, 0.0, 0.95);
	col = mix(col, c_fog, haze);
	col += (hash1(FRAGCOORD.xy + seed) - 0.5) / 255.0;
	COLOR = vec4(col, inside);
}
