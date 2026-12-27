shader_type spatial;
// A torch's fire: tongues of noise rising through a soft teardrop, always facing the camera. Ours (CC BY-SA 4.0).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float power = 2.1;
instance uniform float seed = 0.0;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17; }

void vertex() {
	// turn about the vertical only
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - o;
	vec3 f = normalize(vec3(to.x, 0.0, to.z));
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(f, 0.0), vec4(o, 1.0));
}

void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);       // x -1..1, y 0 at the foot
	float t = TIME * 1.0 + seed * 17.0;
	float sway = (noise(vec2(t * 1.7, u.y * 1.5 - t * 1.2)) - 0.5) * 0.9 * u.y;
	float n = fbm(vec2(u.x * 2.4 + seed * 5.0, u.y * 2.6 - t * 3.1));
	float w = 0.5 * pow(max(u.y + 0.05, 0.0), 0.42) * pow(max(1.0 - u.y, 0.0), 0.8) * 2.0 + 0.03;
	float body = 1.0 - abs(u.x - sway) / max(w, 0.001);
	float d = body + (n - 0.56) * (0.7 + 1.9 * u.y) - u.y * 0.25;
	float a = smoothstep(0.0, 0.42, d) * smoothstep(0.0, 0.07, u.y) * smoothstep(1.0, 0.72, u.y);
	float hot = smoothstep(0.2, 1.0, d) * (1.0 - u.y * 0.55);
	vec3 c = mix(vec3(0.75, 0.09, 0.008), vec3(1.0, 0.36, 0.05), smoothstep(0.0, 0.45, hot));
	c = mix(c, vec3(1.0, 0.6, 0.18), smoothstep(0.4, 0.95, hot));
	ALBEDO = c * a * power * (0.25 + hot);
	ALPHA = 1.0;
}
