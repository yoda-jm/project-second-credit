// Lantern Links felt: a short-pile putting carpet. Fine fibre noise in the colour and the normal, soft mowing
// stripes across the lane, a slight sheen at grazing angles, and round holes cut for the cup and pipe mouths.
shader_type spatial;
render_mode cull_back;

uniform vec3 felt_a : source_color = vec3(0.05, 0.25, 0.065);
uniform vec3 felt_b : source_color = vec3(0.065, 0.29, 0.08);
uniform vec4 holes[5];
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	for (int i = 0; i < 5; i++) {
		if (holes[i].z > 0.0 && distance(p, holes[i].xy) < holes[i].z) {
			discard;
		}
	}
	// lengths of carpet 1 m wide laid side by side, their pile leaning one way or the other
	float seam_x = abs(fract(p.y * 1.0 + 0.5) - 0.5);
	float lay = hash(vec2(floor(p.y + 0.5), 3.0));
	float stripe = lay;
	vec3 c = mix(felt_a, felt_b, lay);
	float px = clamp(length(fwidth(p)) * 130.0, 0.0, 1.0);          // the pile blurs before it can shimmer
	float n1 = mix(vnoise(p * vec2(260.0, 210.0)), 0.5, px);
	float n2 = vnoise(p * 23.0);
	vec2 r1 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec2 r2 = mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * p;
	float n3 = vnoise(r1 * 1.7) * 0.4 + vnoise(r2 * 3.9 + 9.0) * 0.27 + vnoise(r1 * 9.1 + 4.0) * 0.2 + vnoise(r2 * 21.0) * 0.13;
	float tuft = mix(vnoise(p * vec2(120.0, 150.0) + n2), 0.5, px * 0.8);
	c *= 0.55 + 0.45 * n1 + 0.4 * (tuft - 0.3) + 0.12 * (n2 - 0.5);
	// feet and rain: paler, greyer, dustier where people stand; darker damp patches
	float wear = smoothstep(0.42, 0.8, n3) * 0.35;
	if (holes[0].z > 0.0) {
		wear += smoothstep(1.0, 0.15, distance(p, holes[0].xy)) * 0.35;
	}
	float g = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(c, vec3(g) * vec3(1.25, 1.3, 0.95) + vec3(0.012, 0.011, 0.006), wear);
	c *= mix(1.0, 0.72, smoothstep(0.55, 0.25, n3));
	c *= mix(0.6, 1.0, smoothstep(0.0, 0.006, seam_x));
	// grit and bits of leaf blown on
	vec2 gi = floor(p * 38.0);
	float bit = step(0.985, hash(gi)) * smoothstep(0.32, 0.2, length((fract(p * 38.0) - 0.5) * vec2(1.0, 1.8 + hash(gi + 2.0))));
	c = mix(c, vec3(0.13, 0.085, 0.035) * (0.6 + hash(gi + 5.0)), bit);
	ALBEDO = c;
	ROUGHNESS = 0.85 - 0.1 * stripe;
	SPECULAR = 0.3;
	// the pile's micro normal
	float e = 1.0 / 180.0;
	float nx = vnoise((p + vec2(e, 0.0)) * 180.0) - n1;
	float ny = vnoise((p + vec2(0.0, e)) * 180.0) - n1;
	NORMAL_MAP = normalize(vec3(-nx * 1.6, -ny * 1.6, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
	// sheen: pile catches light at grazing angles
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		RIM = fres * 0.25;
	RIM_TINT = 0.6;
}
