shader_type spatial;
// Lacquered gear: helmets (kind 0; UV the angle round the head and the height) and skis (kind 1; UV across and along),
// painted in the athlete's colours under a clear coat, with fine scratches.
uniform vec4 base : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 accent : source_color = vec4(0.1, 0.1, 0.3, 1.0);
uniform int kind = 0;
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
