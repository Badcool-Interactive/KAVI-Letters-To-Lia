shader_type sky;
// Night sky for the miniature diorama: a soft gradient, twinkling stars, a
// moon with a halo, and a faint warm glow along the horizon.
uniform vec3 c_top : source_color = vec3(0.02, 0.03, 0.09);
uniform vec3 c_hor : source_color = vec3(0.20, 0.15, 0.30);
uniform vec3 c_glow : source_color = vec3(0.45, 0.30, 0.42);
uniform vec3 moon_dir = vec3(0.45, 0.35, -0.82);
uniform vec3 c_moon : source_color = vec3(1.0, 0.96, 0.86);

float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, -0.2, 1.0);
	vec3 col = mix(c_hor, c_top, smoothstep(-0.05, 0.6, up));
	col += c_glow * exp(-abs(up) * 9.0) * 0.5;
	vec3 g = floor(d * 260.0);
	float s = h(g);
	float tw = 0.6 + 0.4 * sin(TIME * (1.0 + s * 3.0) + s * 40.0);
	col += vec3(0.9, 0.93, 1.0) * step(0.9975, s) * tw * smoothstep(0.02, 0.3, up);
	float md = distance(d, normalize(moon_dir));
	col += c_moon * (exp(-md * 18.0) * 0.25 + exp(-md * 60.0) * 0.4);
	col = mix(col, c_moon * 1.3, 1.0 - smoothstep(0.028, 0.031, md));
	COLOR = col;
}
