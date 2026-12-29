shader_type spatial;
render_mode cull_disabled;
// Racing suits and bibs. UV is the resting place on the body (x, z in metres), UV2 (y, how much the cloth bunches), so
// panels, seams, stripes and numbers are drawn where a tailor would put them and move with the cloth.

uniform vec4 base : source_color = vec4(0.8, 0.1, 0.1, 1.0);
uniform vec4 accent : source_color = vec4(0.9, 0.9, 0.9, 1.0);
uniform int kind = 0;           // 0 skating, 1 jumping, 2 biathlon, 3 bobsleigh, 4 a bib, 5 a collar
uniform float number = 7.0;
uniform float sheen = 0.5;      // how glossy the cloth is
uniform float bulk = 1.0;       // depth of the folds
uniform sampler2D t_marks : filter_linear_mipmap_anisotropic, repeat_disable;   // digits 0-9, then the word
uniform sampler2D t_folds : filter_linear_mipmap_anisotropic, repeat_enable;    // slopes of bunched cloth
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;

float line(float d, float w) {
	float a = max(fwidth(d), 0.0004);
	return 1.0 - smoothstep(w, w + a, abs(d));
}

float over(float d) {
	float a = max(fwidth(d), 0.0004);
	return smoothstep(-a, a, d);
}

float digit(vec2 p, float n) {    // p in 0..1 across one digit
	if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) {
		return 0.0;
	}
	return texture(t_marks, vec2((n + p.x) / 10.0, (1.0 - p.y) * 0.5)).r;
}

float digits(vec2 p, float h) {   // the number, centred on p = 0, h tall
	float w = h * 0.62;
	float tens = floor(number / 10.0);
	float ones = number - tens * 10.0;
	vec2 q = vec2(p.x, p.y + h * 0.5) / vec2(w, h);
	if (tens < 0.5) {
		return digit(q + vec2(0.5, 0.0), ones);
	}
	return max(digit(q + vec2(1.0, 0.0), tens), digit(q, ones));
}

float word(vec2 p, float w) {
	vec2 q = vec2(p.x / w + 0.5, p.y / (w * 0.14) + 0.5);
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) {
		return 0.0;
	}
	return texture(t_marks, vec2(q.x, 0.5 + (1.0 - q.y) * 0.5)).r;
}

void fragment() {
	float x = UV.x;
	float z = 1.0 - UV.y;
	float y = UV2.x;
	float ax = abs(x);
	bool front = y < 0.0;
	float mx = front ? x : -x;
	bool arm = ax > 0.2 && z > 0.8 && z < 1.35;
	vec3 white = vec3(0.86, 0.87, 0.88);
	vec3 dark = vec3(0.03, 0.03, 0.036);
	vec3 col = base.rgb;
	float seam = 0.0;
	float ink = 0.0;
	if (kind == 4) {
		col = white;
		col = mix(col, base.rgb, over(z - 1.385) * step(ax, 1.0));
		col = mix(col, accent.rgb, line(z - 1.375, 0.006));
		col = mix(col, dark, digits(vec2(mx, z - 1.235), 0.15));
		col = mix(col, base.rgb * 0.8, word(vec2(mx, z - 1.115), 0.2));
	} else if (kind == 5) {
		col = accent.rgb;
	} else {
		// long panels down the flanks and the outside of the legs, curving in at the waist
		float hipx = 0.112 + 0.05 * smoothstep(1.12, 0.7, z) + 0.03 * smoothstep(1.1, 1.35, z) + 0.012 * sin(z * 9.0);
		float panel = (z < 1.36 && !arm) ? over(ax - hipx) : 0.0;
		if (z < 0.55) {
			panel = max(panel, over(0.5 - z - (ax - 0.1) * 1.6));
		}
		float yoke = over(z - (1.40 - ax * 0.35 + (front ? 0.0 : 0.02)));
		col = mix(col, accent.rgb, panel);
		if (kind == 0) {
			col = mix(col, dark, yoke * step(z, 2.0));
			col = mix(col, accent.rgb, line(z - (1.40 - ax * 0.35 + (front ? 0.0 : 0.02)), 0.007));
			col = mix(col, white, digits(vec2(mx, z - 1.235), 0.11) * (front ? 0.0 : 1.0));
			col = mix(col, white, word(vec2(mx, z - 1.29), 0.2) * (front ? 1.0 : 0.0));
		} else if (kind == 3) {
			yoke = over(z - 1.295);
			col = mix(col, white, yoke);
			col = mix(col, white, digits(vec2(mx, z - 1.2), 0.13));
		} else {
			col = mix(col, accent.rgb, yoke);
		}
		if (arm) {      // hoops on the sleeve
			col = mix(col, accent.rgb, over(1.045 - z));
			col = mix(col, white, line(z - 1.05, 0.007));
		}
		// stitched seams: panel edges, down the middle, round the knees
		seam = max(seam, (z < 1.36 && !arm) ? line(ax - hipx, 0.0011) : 0.0);
		seam = max(seam, line(z - (1.40 - ax * 0.35 + (front ? 0.0 : 0.02)), 0.0011) * step(kind == 0 ? 9.0 : 0.0, 1.0));
		seam = max(seam, (z > 0.86 && z < 1.5) ? line(x, front ? 0.0022 : 0.0011) : 0.0);
	}
	// folds: across the limbs at the joints, slack between them
	vec2 fuv = vec2(x + y * 1.1, z) * vec2(2.7, 3.3) + vec2(0.0, x * 1.2);
	vec2 f1 = texture(t_folds, fuv).rg - 0.5;
	vec2 f2 = texture(t_folds, fuv * 2.3 + 0.37).rg - 0.5;
	float k = (1.0 - UV2.y) * bulk;
	vec3 grain = texture(t_detail, vec2(x + y, z) * 9.0).rgb;
	// the weave, only where it can be seen
	vec2 wv = vec2(x + y, z) * 900.0;
	float near = 1.0 - smoothstep(0.15, 0.6, fwidth(wv.x) + fwidth(wv.y));
	float weave = (sin(wv.x * 6.283) * sin(wv.y * 6.283)) * near;
	vec3 n = normalize(NORMAL);
	vec3 tx = normalize(dFdx(VERTEX) + vec3(1e-7));
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(vec2(x + y * 1.1, z));
	vec2 uy = dFdy(vec2(x + y * 1.1, z));
	float det = ux.x * uy.y - ux.y * uy.x;
	vec3 T = (px * uy.y - py * ux.y) * sign(det);
	vec3 B = (py * ux.x - px * uy.x) * sign(det);
	T /= max(length(T), 1e-7);
	B /= max(length(B), 1e-7);
	vec2 sl = (f1 * 1.1 + f2 * 0.5) * k;
	NORMAL = normalize(n - (T * sl.x + B * sl.y));
	col *= 1.0 - 0.55 * seam;
	col *= 0.93 + 0.14 * grain.r + weave * 0.07;
	col *= 1.0 - 0.25 * k * clamp(length(f1) * 1.4, 0.0, 1.0);
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.6);      // dyed cloth, not light
	ALBEDO = col * 0.66;
	ROUGHNESS = clamp(mix(0.85, 0.36, sheen) + (grain.g - 0.5) * 0.2 + seam * 0.3, 0.1, 1.0);
	SPECULAR = mix(0.3, 0.55, sheen);
	RIM = 0.12;
	RIM_TINT = 0.7;
	if (!FRONT_FACING) {
		ALBEDO *= 0.35;
	}
}
