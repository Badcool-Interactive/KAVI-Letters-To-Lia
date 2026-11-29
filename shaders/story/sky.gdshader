shader_type canvas_item;
// Night (or dusk) sky: smooth dithered gradient, a moon with a layered halo,
// twinkling stars that thin out towards the horizon, soft clouds lit from
// the moon's side, and a faint band of the Milky Way.
#include "res://shaders/story/common.gdshaderinc"

uniform vec3 c_top : source_color = vec3(0.03, 0.05, 0.13);
uniform vec3 c_mid : source_color = vec3(0.10, 0.12, 0.28);
uniform vec3 c_hor : source_color = vec3(0.38, 0.26, 0.42);
uniform vec3 c_moon : source_color = vec3(1.0, 0.96, 0.86);
uniform vec3 c_cloud : source_color = vec3(0.16, 0.17, 0.32);
uniform vec3 c_cloud_lit : source_color = vec3(0.62, 0.60, 0.78);
uniform vec2 moon = vec2(1180.0, 250.0);     // design units (world, depth 0)
uniform float moon_r = 42.0;
uniform float horizon = 720.0;
uniform float stars_k = 1.0;
uniform float cloud_k = 0.45;
uniform float dawn = 0.0;

void fragment() {
	vec2 w = world_at(SCREEN_UV);
	float t = clamp((w.y - 0.0) / horizon, 0.0, 1.0);
	vec3 col = t < 0.55 ? mix(c_top, c_mid, smoothstep(0.0, 0.55, t)) : mix(c_mid, c_hor, pow((t - 0.55) / 0.45, 1.4));
	// the Milky Way: a soft diagonal band of dust and faint stars
	vec2 mw = w * 0.0021;
	float band = exp(-pow((w.y - (520.0 - w.x * 0.32)) / 170.0, 2.0));
	float dust = fbm(mw * 3.0 + vec2(TIME * 0.003, 0.0));
	col += vec3(0.30, 0.28, 0.52) * band * dust * 0.22 * stars_k;
	// stars: three sizes, twinkling, fewer near the horizon
	for (int l = 0; l < 3; l++) {
		float cell = 9.0 + float(l) * 7.0;
		vec2 g = floor(w / cell);
		float h = hash1(g + float(l) * 31.7);
		float on = step(0.985 - float(l) * 0.004 - band * 0.012, h);
		vec2 c = (g + vec2(hash1(g + 2.1), hash1(g + 5.3))) * cell;
		float d = length(w - c);
		float tw = 0.55 + 0.45 * sin(TIME * (0.8 + h * 2.4) + h * 60.0);
		col += vec3(0.85, 0.90, 1.0) * on * tw * exp(-d * d / (0.6 + float(l) * 0.9)) * stars_k * (1.0 - t * 0.9);
	}
	// the moon and its halo (several soft layers, no hard rings)
	float md = length(w - moon);
	col += c_moon * (exp(-md / 420.0) * 0.10 + exp(-md / 140.0) * 0.16 + exp(-md / 55.0) * 0.22) * (1.0 - dawn * 0.6);
	float disc = 1.0 - smoothstep(moon_r - 1.2, moon_r + 1.2, md);
	// a few soft craters
	float crater = fbm((w - moon) * 0.08 + 3.0);
	col = mix(col, c_moon * (0.92 + 0.10 * crater), disc * (1.0 - dawn * 0.5));
	// clouds: soft, slow, lit on the side facing the moon
	vec2 cp = vec2(w.x * 0.0016 + TIME * 0.0035, w.y * 0.0042);
	float n = fbm(cp);
	float cov = smoothstep(1.0 - cloud_k, 1.18 - cloud_k, n) * smoothstep(80.0, 260.0, w.y) * (1.0 - smoothstep(horizon - 120.0, horizon, w.y));
	float n_toward = fbm(cp + normalize(moon - w) * 0.03);
	float lit = clamp((n - n_toward) * 7.0 + 0.25, 0.0, 1.0) * (0.35 + 0.65 * exp(-md / 520.0));
	col = mix(col, mix(c_cloud, c_cloud_lit, lit), cov * 0.85);
	col += (hash1(FRAGCOORD.xy + TIME) - 0.5) / 255.0;
	COLOR = vec4(col, 1.0);
}
