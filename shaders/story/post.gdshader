shader_type canvas_item;
// Over the whole frame: soft bloom from blurred bright light, a gentle grade
// (cool shadows, warm lights), vignette and fine film grain. Optional
// depth-of-field style blur for close-ups (blur_k) and letterbox bars.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom_k = 0.55;
uniform float bloom_thr = 0.45;   // only light brighter than this blooms
uniform float vignette_k = 0.55;
uniform float grain_k = 0.035;
uniform float blur_k = 0.0;
uniform float letterbox = 0.0;
uniform vec3 lift : source_color = vec3(0.02, 0.03, 0.07);
uniform vec3 gain : source_color = vec3(1.04, 1.0, 0.96);

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 base = textureLod(screen_tex, uv, blur_k).rgb;
	vec3 b1 = textureLod(screen_tex, uv, 3.0).rgb;
	vec3 b2 = textureLod(screen_tex, uv, 5.0).rgb;
	vec3 bloom = max(b1 - bloom_thr, 0.0) * 0.8 + max(b2 - bloom_thr + 0.1, 0.0) * 1.2;
	vec3 col = base + bloom * bloom_k;
	col = lift + col * gain;
	vec2 d = uv - 0.5;
	col *= 1.0 - dot(d, d) * vignette_k * 1.6;
	col += (h(FRAGCOORD.xy + fract(TIME) * 100.0) - 0.5) * grain_k;
	float lb = step(uv.y, letterbox) + step(1.0 - letterbox, uv.y);
	col = mix(col, vec3(0.0), lb);
	COLOR = vec4(col, 1.0);
}
