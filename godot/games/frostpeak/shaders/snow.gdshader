shader_type spatial;
// Snow, from three photographed kinds: fresh and wind-blown on open ground at two scales, so no repeat shows, and rolled
// snow where machines have been (`packed`). Drifts a few metres wide shade it further off. Blue in the shade, a few glints in
// the sun. In world space, so any mesh can wear it.

uniform vec3 tint : source_color = vec3(0.89, 0.91, 0.94);
uniform vec3 shade : source_color = vec3(0.81, 0.85, 0.915);
uniform float bump_scale = 0.35;
uniform float sparkle = 1.0;
uniform float packed = 0.0;  // 0 as it fell, 1 rolled hard
uniform sampler2D t_fresh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_wind : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_packed : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mark_tex : source_color, hint_default_white;  // optional markings (lines), world XZ
uniform vec4 mark_rect = vec4(0.0, 0.0, 0.0, 0.0);              // x0, z0, width, depth of the markings
uniform bool mark_local = false;                                  // markings in a local frame: its origin and axes
uniform vec3 mark_o = vec3(0.0);
uniform vec3 mark_x = vec3(1.0, 0.0, 0.0);
uniform vec3 mark_z = vec3(0.0, 0.0, 1.0);

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float dist = length(VERTEX);
	vec2 p = abs(wnorm.y) > 0.35 ? wpos.xz : vec2(wpos.x + wpos.z, wpos.y);
	vec2 turned = vec2(p.x * 0.83 - p.y * 0.56, p.x * 0.56 + p.y * 0.83);
	vec3 a = texture(t_fresh, p / 3.1).rgb;
	vec3 b = texture(t_wind, turned / 11.0).rgb;
	vec3 far_b = texture(t_wind, p / 61.0).rgb;
	vec3 k = texture(t_packed, turned / 4.3).rgb;
	float patchy = texture(t_cloud, turned / 47.0).r;
	float broad = texture(t_cloud, p / 390.0).r;
	float rolled = clamp(packed, 0.0, 1.0);
	// near: the grain; from a few metres on: ripples; far: drifts
	float fine = 1.0 - smoothstep(10.0, 45.0, dist);
	float mid = 1.0 - smoothstep(60.0, 260.0, dist);
	vec2 s = (a.rg - 0.5) * 1.5 * fine + (b.rg - 0.5) * mix(0.4, 1.5, patchy) * mid + (far_b.rg - 0.5) * mix(0.9, 0.45, smoothstep(80.0, 400.0, dist));
	s = mix(s, (k.rg - 0.5) * 1.1 * fine + (b.rg - 0.5) * 0.35 * mid, rolled) * (bump_scale / 0.35);
	float hollow = mix(mix(0.55, a.b, fine) * 0.4 + b.b * 0.35 + far_b.b * 0.25, k.b * 0.6 + 0.3, rolled);
	vec3 col = mix(shade, tint, smoothstep(0.1, 0.75, hollow * 0.7 + broad * 0.5));
	col *= mix(0.96, 1.0, smoothstep(0.15, 0.6, hollow)) * mix(1.0, 0.93, rolled);
	float painted = 0.0;
	if (mark_rect.z != 0.0) {
		vec3 mp = mark_local ? vec3(dot(wpos - mark_o, mark_x), 0.0, dot(wpos - mark_o, mark_z)) : wpos;
		vec2 uv = (mp.xz - mark_rect.xy) / mark_rect.zw;
		if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
			vec4 m = texture(mark_tex, uv);
			// dye sprayed on the snow: thin over the grains that stand up, gone in patches
			float grain = a.b * 0.6 + b.b * 0.4;
			painted = m.a * smoothstep(0.1, 0.5, 1.15 - grain * 0.9) * mix(0.72, 0.96, patchy);
			col = mix(col, m.rgb * (0.8 + 0.3 * grain), painted);
		}
	}
	ALBEDO = col;
	vec3 bn = normalize(wnorm + (abs(wnorm.y) > 0.35 ? vec3(s.x, 0.0, -s.y) : vec3(s.x * 0.7, s.y, s.x * 0.7)));
	// glints: tiny facets, each tilted its own way, so the sun catches a few of them at a time
	float near = 1.0 - smoothstep(14.0, 55.0, dist);
	float facet = 0.0;
	if (near > 0.0) {
		vec3 cell = floor(wpos * 80.0);
		facet = step(0.991, hash(cell)) * (1.0 - painted) * near * sparkle;
		vec3 tilt = vec3(hash(cell + 17.0), hash(cell + 41.0), hash(cell + 73.0)) * 2.0 - 1.0;
		bn = normalize(mix(bn, normalize(bn + tilt * 0.45), clamp(facet, 0.0, 1.0)));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	ROUGHNESS = mix(mix(0.82, 0.6, rolled), 0.12, clamp(facet, 0.0, 1.0));
	SPECULAR = 0.3;
	AO = mix(0.9, 1.0, smoothstep(0.1, 0.6, hollow));
	// light goes a little way in: the shade side of a ripple is never quite dark
	BACKLIGHT = vec3(0.05, 0.065, 0.085);
}
