shader_type spatial;
// The harbour at dusk: near-black water, small crossing ripples, the sky's light broken on them. Our own (CC BY-SA 4.0).
uniform float quay_z = 0.0;  // the quay wall: the water near it mirrors dark stone instead of sky
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 noised(vec2 p) {  // value and gradient
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f);
	float a = hash(i), b = hash(i + vec2(1, 0)), c = hash(i + vec2(0, 1)), d = hash(i + vec2(1, 1));
	return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y,
			du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 g = vec2(0.0);
	float f = 1.1, a = 0.13;
	vec2 dir = vec2(0.8, 0.6);
	for (int i = 0; i < 5; i++) {
		g += noised(p * vec2(1.0, 1.5) * f + dir * TIME * (0.35 + 0.12 * float(i))).yz * a;
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
		dir = -dir.yx;
		f *= 1.9;
		a *= 0.72;
	}
	float far = clamp(-VERTEX.z / 30.0, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(-g.x * (1.0 - 0.7 * far), 1.0, -g.y * (1.0 - 0.7 * far), 0.0)).xyz);
	float wall = exp(-max(0.0, quay_z - wpos.z + g.y * 0.8) * 1.5);
	ALBEDO = mix(vec3(0.016, 0.034, 0.036), vec3(0.01, 0.014, 0.012), wall);
	ROUGHNESS = 0.16 + 0.12 * far;
	SPECULAR = 0.6 * (1.0 - 0.75 * wall);
}
