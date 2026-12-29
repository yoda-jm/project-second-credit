shader_type spatial;
// A three-stripe flag in a light wind: folds run from the hoist down to the fly, which sags; each flag at its own moment.
render_mode cull_disabled;

uniform vec3 c0 : source_color = vec3(0.8, 0.1, 0.15);
uniform vec3 c1 : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 c2 : source_color = vec3(0.1, 0.2, 0.6);

varying float slope;

float wave(vec2 q, float ph, float t) {
	float a = q.x * 7.5 + q.y * 2.6 + ph;
	return (sin(a - t * 4.2) * 0.15 + sin(a * 1.9 - t * 6.1 + 1.3) * 0.045) * smoothstep(0.0, 0.5, q.x) + sin(q.y * 9.0 + ph - t * 2.0) * 0.02 * q.x;
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = fract(sin(dot(o.xz, vec2(12.99, 78.23))) * 437.5) * 6.28;
	float slack = 0.5 + 0.5 * sin(ph * 3.0 + TIME * 0.35);          // the wind comes and goes
	float t = TIME + ph;
	vec2 q = UV;
	float z = wave(q, ph, t);
	float dx = (wave(q + vec2(0.02, 0.0), ph, t) - z) / 0.02;
	float dy = (wave(q + vec2(0.0, 0.02), ph, t) - z) / 0.02;
	VERTEX.x -= q.x * (0.1 + 0.28 * slack);
	VERTEX.y -= q.x * q.x * (0.14 + 0.5 * slack);
	VERTEX.z += z;
	NORMAL = normalize(vec3(-dx * 0.6, dy * 0.7, 1.0));
	slope = dx;
}

void fragment() {
	float u = UV.x * 3.0;
	float w = max(fwidth(u), 0.001);
	vec3 c = mix(mix(c0, c1, smoothstep(1.0 - w, 1.0 + w, u)), c2, smoothstep(2.0 - w, 2.0 + w, u));
	c *= mix(1.0, 0.8, smoothstep(0.03, 0.0, min(min(UV.y, 1.0 - UV.y), 1.0 - UV.x)));     // the hem
	ALBEDO = c * 0.8 * (1.0 - 0.22 * smoothstep(0.2, 1.4, abs(slope)));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = c * 0.35;
}
