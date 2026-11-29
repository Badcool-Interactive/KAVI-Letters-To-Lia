// Shared helpers for the story art experiments (0.8.45). World space is the
// 1920 x 1080 design space; each layer has a parallax depth (0 far, 1 near).
uniform vec3 cam = vec3(960.0, 540.0, 1.0);   // camera centre (design units) and zoom
uniform float scale = 1.0;                     // design -> screen pixels
uniform vec2 screen = vec2(1920.0, 1080.0);    // viewport size in pixels
uniform float depth = 1.0;

float hash1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return s;
}

// The world point under this pixel for a layer at `depth`.
vec2 world_at(vec2 screen_uv) {
	vec2 rel = (screen_uv * screen - screen * 0.5) / scale;
	float z = 1.0 + (cam.z - 1.0) * depth;
	return rel / z + vec2(960.0, 540.0) + (cam.xy - vec2(960.0, 540.0)) * vec2(depth, depth * 0.6);
}

// How many design units one screen pixel covers on this layer (for soft edges).
float px_world() {
	float z = 1.0 + (cam.z - 1.0) * depth;
	return 1.0 / (scale * z);
}
