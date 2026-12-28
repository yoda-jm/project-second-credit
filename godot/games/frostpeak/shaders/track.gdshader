shader_type spatial;
// A groomed ski course: rolled snow (a scan) with the corduroy the groomer's comb leaves along it, worn away down the
// middle where skiers skate, their long slanting strokes pressed in. UV: x across (0..1), y along (metres).

uniform vec3 tint : source_color = vec3(0.875, 0.898, 0.93);
uniform vec3 shade : source_color = vec3(0.76, 0.81, 0.885);
uniform float width = 6.0;
uniform sampler2D t_packed : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_fresh : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnorm;

float hash2(vec2 p) {
	p = fract(p * vec2(0.3183099, 0.3678794) + 0.1) * 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// one skier's strokes: pressed grooves slanting away from the middle, in turn left and right; returns depth and slope
vec2 strokes(vec2 p, float seed) {
	float side = sign(p.x);
	float row = floor(p.y / 2.6 + side * 0.25);
	float r = hash2(vec2(row, side + seed));
	float along = (fract(p.y / 2.6 + side * 0.25) - 0.5) * 2.6 + (r - 0.5) * 0.8;
	float d = along - (abs(p.x) - 0.5) * (2.3 + r);      // a line leaving the middle at about 20 degrees
	float w = 0.10;
	float reach = smoothstep(0.12, 0.3, abs(p.x)) * smoothstep(1.5 + r * 0.5, 0.8, abs(p.x));
	float g = exp(-d * d / (w * w)) * reach * step(0.25, r);
	return vec2(g, -2.0 * d / w * g);
}

void fragment() {
	float across = (UV.x - 0.5) * width;
	// the edge crumbles into the loose snow
	float rag = (texture(t_cloud, wpos.xz / 5.0).r - 0.5) * 0.16 + (texture(t_fresh, wpos.xz / 1.9).b - 0.5) * 0.08;
	float edge = smoothstep(0.02, 0.15, UV.x + rag) * smoothstep(0.98, 0.85, UV.x - rag);
	float dist = length(VERTEX);
	vec3 a = texture(t_packed, vec2(across, UV.y) / 2.6).rgb;
	vec3 b = texture(t_packed, vec2(across, UV.y).yx / 0.71).rgb;
	vec3 f = texture(t_fresh, wpos.xz / 1.9).rgb;
	float broad = texture(t_cloud, wpos.xz / 23.0).r;
	// the comb's ribs, crumbled here and there, trodden flat in the middle
	float trod = smoothstep(1.6, 0.5, abs(across) + (broad - 0.5) * 1.6) * 0.85;
	float ph = across * 6.2831 / 0.042 + (a.r - 0.5) * 2.0;
	float seen = 1.0 - smoothstep(0.35, 1.1, fwidth(ph));
	float rib = (1.0 - trod) * smoothstep(0.2, 0.55, a.b + broad * 0.4) * edge;
	vec2 s1 = strokes(vec2(across - 0.25, UV.y), 1.0);
	vec2 s2 = strokes(vec2(across + 0.35, UV.y + 1.1), 5.0);
	vec2 st = (s1 + s2 * 0.7) * edge;
	vec2 slope = (a.rg - 0.5) * 0.5 + (b.rg - 0.5) * 0.5;
	slope = mix((f.rg - 0.5) * 1.3, slope, edge);
	slope.x += cos(ph) * 0.55 * rib * seen;
	slope.y -= st.y * 0.16;
	float low = clamp(0.5 - a.b, 0.0, 0.5) * 0.45 + st.x * 0.2 + rib * (0.5 - 0.5 * sin(ph)) * 0.25 * seen;
	vec3 col = mix(tint, shade, clamp(low * 1.1 + trod * 0.12, 0.0, 1.0));
	ALBEDO = col * (0.94 + 0.1 * broad);
	ROUGHNESS = mix(0.85, 0.5, clamp(trod * 0.5 + st.x * 0.6, 0.0, 1.0));
	SPECULAR = 0.3;
	vec3 n = normalize(wnorm - vec3(slope.x, 0.0, slope.y) * mix(1.0, 0.55, smoothstep(20.0, 90.0, dist)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
