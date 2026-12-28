shader_type spatial;
// Lacquered gear: helmets (kind 0; UV the angle round the head and the height) and skis (kind 1; UV across and along),
// painted in the athlete's colours under a clear coat, with fine scratches.
uniform vec4 base : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 accent : source_color = vec4(0.1, 0.1, 0.3, 1.0);
uniform int kind = 0;           // 2: a bobsled, by place on the sled
uniform float number = 7.0;
varying vec3 rest;
varying float facing;
uniform sampler2D t_marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;

float over(float d) {
	float a = max(fwidth(d), 0.0005);
	return smoothstep(-a, a, d);
}

float word(vec2 q) {
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return 0.0;
	}
	return texture(t_marks, vec2(q.x, 0.5 + (1.0 - q.y) * 0.5)).r;
}

void vertex() {
	rest = VERTEX;
	facing = NORMAL.x * sign(VERTEX.x);
}

float digits(vec2 p, float h) {   // the number, centred, h tall
	float w = h * 0.62;
	float tens = floor(number / 10.0);
	vec2 q = vec2(p.x / w, p.y / h + 0.5) + vec2(tens > 0.5 ? 1.0 : 0.5, 0.0);
	float n = q.x < 1.0 && tens > 0.5 ? tens : number - tens * 10.0;
	q.x = tens > 0.5 && q.x >= 1.0 ? q.x - 1.0 : q.x;
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return 0.0;
	}
	return texture(t_marks, vec2((n + q.x) / 10.0, (1.0 - q.y) * 0.5)).r;
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 d = texture(t_detail, uv * (kind == 0 ? vec2(1.0, 1.5) : vec2(0.25, 4.0))).rgb;
	vec3 col;
	if (kind == 0) {
		float a = abs(uv.x) / 1.5;     // 0 at the face, 1 at the back
		col = vec3(0.84, 0.85, 0.87);
		float sweep = uv.y - (0.62 - 0.55 * a);
		col = mix(col, base.rgb, over(sweep) * over(0.36 - sweep));
		col = mix(col, accent.rgb, over(sweep - 0.36));
		col = mix(col, vec3(0.04), over(-0.52 - uv.y));
		float side = sign(uv.x);
		col = mix(col, vec3(0.05, 0.06, 0.08), word(vec2((uv.x * side - 0.62) * 1.5 * side + (side < 0.0 ? 1.0 : 0.0), (uv.y + 0.30) / 0.17)));
	} else if (kind == 2) {
		// the nose is at +z, the crew's left at +x
		d = texture(t_detail, vec2(rest.z, rest.y + rest.x * 0.7) * 0.8).rgb;
		float side = sign(rest.x);
		bool top = abs(rest.x) < 0.27 && rest.y > 0.36 && rest.z > 0.9;
		float sweep = rest.y - (0.30 + 0.10 * sin((rest.z + 1.9) * 1.1));
		col = base.rgb;
		col = mix(col, vec3(0.84), over(sweep + 0.055) * over(0.075 - sweep));
		col = mix(col, accent.rgb, over(sweep + 0.04) * over(0.06 - sweep));
		col = mix(col, vec3(0.84), over(rest.z - 1.62));
		if (top) {
			vec2 q = vec2(rest.x, 1.32 - rest.z);
			col = mix(col, vec3(0.86), over(0.15 - length(q)));
			col = mix(col, vec3(0.04), digits(q, 0.17));
		} else {
			vec2 q = vec2(-rest.z * side + 0.35 * side, rest.y - 0.345);
			col = mix(col, vec3(0.86), over(0.105 - length(q)));
			col = mix(col, vec3(0.04), digits(q, 0.12));
			col = mix(col, vec3(0.88), word(vec2(-(rest.z + 0.55) * side / 0.8 + 0.5, (rest.y - 0.2) / 0.085)));
		}
		if (rest.z < 0.96 && facing < -0.2 || (rest.z < 0.93 && rest.y < 0.17)) {
			col = vec3(0.035, 0.036, 0.04);     // bare carbon inside
		}
		// the cowling is made in pieces: hairline gaps
		float gap = min(abs(rest.z - 0.93), abs(rest.z + 1.02));
		col *= mix(0.25, 1.0, smoothstep(0.001, 0.004, gap));
	} else {
		col = base.rgb;
		float v = uv.y;
		col = mix(col, vec3(0.86), over(v - 0.70 + abs(uv.x - 0.5) * 0.12));
		col = mix(col, accent.rgb, over(v - 0.745 + abs(uv.x - 0.5) * 0.12));
		col = mix(col, vec3(0.86), over(0.10 - v));
		col = mix(col, vec3(0.92), word(vec2(1.0 - (v - 0.44) / 0.24, (uv.x - 0.16) / 0.68)));
		col *= mix(1.0, 0.75, over(abs(uv.x - 0.5) - 0.47));
	}
	float scratch = smoothstep(0.62, 0.8, d.b);
	ALBEDO = mix(col, col * 0.8 + 0.06, scratch * 0.5) * 0.75;
	ROUGHNESS = 0.24 + 0.2 * scratch + 0.12 * d.g;
	CLEARCOAT = 0.7;
	CLEARCOAT_ROUGHNESS = 0.06 + 0.12 * d.r;
}
