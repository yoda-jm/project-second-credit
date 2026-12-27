// Lantern Links felt: a short-pile putting carpet. Fine fibre noise in the colour and the normal, soft mowing
// stripes across the lane, a slight sheen at grazing angles, and round holes cut for the cup and pipe mouths.
shader_type spatial;
render_mode cull_back;

uniform vec3 felt_a : source_color = vec3(0.06, 0.165, 0.065);
uniform vec3 felt_b : source_color = vec3(0.07, 0.185, 0.075);
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D turf : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_n : filter_linear_mipmap_anisotropic, repeat_enable;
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
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);      // the scan lies along the world, not each cell
	BINORMAL = -normalize(vec3(0.0, 0.0, 1.0) - NORMAL * NORMAL.z);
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
	vec3 c = mix(felt_a, felt_b, lay);
	// the tufts, one scan at two places so they never line up twice
	vec2 tq = p * vec2(2.4, 3.4);
	float pick = smoothstep(0.4, 0.6, texture(cloud, p * 0.27 + 0.6).r);
	float pile = mix(texture(turf, tq).r, texture(turf, tq * 1.07 + 0.37).r, pick);
	float n2 = texture(cloud, p * 1.7).r;
	float n3 = texture(cloud, p * 0.19).r * 0.65 + texture(cloud, p.yx * 0.61 + 0.3).r * 0.35;
	c *= (0.12 + 1.75 * pile) * (0.9 + 0.2 * n2);
	// feet and rain: paler, greyer, dustier where people stand; darker damp patches
	float wear = smoothstep(0.5, 0.95, n3) * 0.35;
	if (holes[0].z > 0.0) {
		wear += smoothstep(1.0, 0.15, distance(p, holes[0].xy)) * 0.35;
	}
	float g = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(c, vec3(g) * vec3(0.95, 1.3, 0.8) + vec3(0.006, 0.008, 0.004), wear);
	c *= mix(1.0, 0.85, smoothstep(0.5, 0.2, n3));
	c *= mix(0.6, 1.0, smoothstep(0.0, 0.006, seam_x));
	// grit and bits of leaf blown on
	vec2 gi = floor(p * 38.0);
	float bit = step(0.994, hash(gi)) * smoothstep(0.1 + 0.25 * hash(gi + 9.0), 0.08, length((fract(p * 38.0) - 0.5) * vec2(1.0, 1.8 + hash(gi + 2.0))));
	c = mix(c, vec3(0.13, 0.085, 0.035) * (0.6 + hash(gi + 5.0)), bit);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	NORMAL_MAP = mix(texture(turf_n, tq).rgb, texture(turf_n, tq * 1.07 + 0.37).rgb, pick);
	NORMAL_MAP_DEPTH = 0.5;
	// sheen: pile catches light at grazing angles
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	RIM = fres * 0.35;
	RIM_TINT = 0.6;
}
