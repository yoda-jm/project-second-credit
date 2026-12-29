shader_type spatial;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define OUT(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define OUT(c) (c)
#endif
// The cave's earth as one unbroken surface: a fine sheet pushed forward where there is soil and back to the rock wall
// where it has been dug, read from a small map (one texel a cell: R soil, G the rock around the cave). Cells melt into
// each other, tunnels get rough round edges, and digging is only a texel fading. Scans: soil, grit, rock (CC0).

uniform sampler2D t_map : filter_linear, repeat_disable;
uniform vec2 map_size = vec2(64.0, 40.0);
uniform vec2 map_from = vec2(-12.0, -9.0);  // the cell of the first texel
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_soil_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grit_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rock_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 soil_tint : source_color = vec3(0.42, 0.3, 0.2);
uniform vec3 rock_tint : source_color = vec3(0.3, 0.27, 0.25);
uniform vec2 door = vec2(-99.0);   // where the way out stands open: no soil in front of its frame
uniform float grit = 0.5;     // how stony the soil is
uniform float damp = 0.25;

const float BACK = -0.52;
const float FRONT = 0.4;

varying vec3 wp;
varying vec3 wn;
varying float v_occ;
varying float v_front;

float soil_at(vec2 p) {
	vec2 q = p + (vec2(textureLod(t_cloud, p * 0.19, 3.0).r, textureLod(t_cloud, p * 0.19 + 0.37, 3.0).r) - 0.5) * 0.34;
	return textureLod(t_map, (vec2(q.x, -q.y) - map_from + 0.5) / map_size, 0.0).r;
}

float height(vec2 p, out float occ) {
	float a = textureLod(t_cloud, p * 0.11 + 0.2, 2.0).r;
	float b = textureLod(t_cloud, p * 0.47, 3.0).r;
	occ = soil_at(p);
	float v = occ + (b - 0.5) * 0.2;
	float s = smoothstep(0.22, 0.7, v);
	float lump = (a - 0.5) * 0.16 + (b - 0.5) * 0.13;
	s = min(s, smoothstep(0.52, 0.66, max(abs(p.x - door.x), abs(p.y - door.y - 0.02))));
	return mix(BACK + lump * 1.2, FRONT + lump, s);
}

void vertex() {
	vec2 p = VERTEX.xy + MODEL_MATRIX[3].xy;
	float occ, o2;
	const float e = 0.07;
	float h = height(p, occ);
#ifdef ONLY_SHAPE
	VERTEX.z = h - 0.03;
#else
	float hx = height(p + vec2(e, 0.0), o2) - height(p - vec2(e, 0.0), o2);
	float hy = height(p + vec2(0.0, e), o2) - height(p - vec2(0.0, e), o2);
	VERTEX.z = h;
	NORMAL = normalize(vec3(-hx, -hy, 2.0 * e));
	wp = vec3(p, h);
	wn = NORMAL;
	v_occ = occ;
	v_front = smoothstep(BACK, FRONT, h);
#endif
}

void fragment() {
#ifndef ONLY_SHAPE
	if (abs(wp.x - door.x) < 0.36 && abs(wp.y - door.y + 0.03) < 0.42) { discard; }      // a passage opens here
	vec3 n = normalize(wn);
	float w = pow(clamp(n.z, 0.0, 1.0), 3.0);                 // how much the surface faces us
	vec2 uf = wp.xy * 0.2;
	vec2 us = (abs(n.x) > abs(n.y) ? wp.zy : wp.xz) * 0.42;   // the walls of a tunnel
	vec2 dx = abs(n.x) > abs(n.y) ? dFdx(wp.zy) : dFdx(wp.xz);
	vec2 dy = abs(n.x) > abs(n.y) ? dFdy(wp.zy) : dFdy(wp.xz);
	float cl = texture(t_cloud, wp.xy * 0.07).r;
	float cf = texture(t_cloud, wp.xy * 0.31 + 0.6).r;
	float bed = texture(t_cloud, vec2(wp.x * 0.012 + 0.3, wp.y * 0.11 + cl * 0.06)).r;   // the layers it was laid in
	float bedrock = texture(t_map, (vec2(wp.x, -wp.y) - map_from + 0.5) / map_size).g;

	vec3 soil = LIN(texture(t_soil, uf).rgb);
	vec3 soil_n = texture(t_soil_n, uf).rgb * 2.0 - 1.0;
	vec3 g = LIN(texture(t_grit, wp.xy * 0.33 + 0.21).rgb);
	vec3 g_n = texture(t_grit_n, wp.xy * 0.33 + 0.21).rgb * 2.0 - 1.0;
	vec3 r = LIN(texture(t_rock, wp.xy * 0.13).rgb);
	vec3 r_n = texture(t_rock_n, wp.xy * 0.13).rgb * 2.0 - 1.0;
	vec3 s = LIN(textureGrad(t_soil, us, dx * 0.42, dy * 0.42).rgb);
	vec3 s_n = textureGrad(t_soil_n, us, dx * 0.42, dy * 0.42).rgb * 2.0 - 1.0;

	// everything brought to the same middle brightness, then given the cave's colours
	soil = soil / vec3(0.2, 0.09, 0.05);
	s = s / vec3(0.2, 0.09, 0.05);
	vec3 g1 = g / vec3(0.13, 0.11, 0.08);
	vec3 r1 = r / vec3(0.24, 0.16, 0.1);
	soil = mix(vec3(dot(soil, vec3(0.34, 0.36, 0.3))), soil, 0.6);
	s = mix(vec3(dot(s, vec3(0.34, 0.36, 0.3))), s, 0.75);
	vec3 sg = LIN(textureGrad(t_grit, us * 1.6, dx * 0.67, dy * 0.67).rgb) / vec3(0.13, 0.11, 0.08);
	s = mix(s, sg, smoothstep(0.42, 0.62, texture(t_cloud, us * 0.8 + 0.4).r) * 0.75);      // stones stick out of the cut
	s *= 0.55 + 0.9 * texture(t_cloud, us * 2.3).r;      // torn by the spade: lumps and hollows
	float stony = smoothstep(0.62 - grit * 0.45, 0.8 - grit * 0.3, bed * 0.3 + cf * 0.42 + cl * 0.42);
	vec3 front = mix(soil * LIN(soil_tint), g1 * mix(LIN(soil_tint), vec3(0.26, 0.24, 0.22), 0.45), stony);
	vec3 front_n = mix(soil_n * vec3(1.5, 1.5, 1.0), g_n * vec3(1.3, 1.3, 1.0), stony);
	front *= mix(0.72, 1.15, bed) * mix(0.66, 1.25, cl);
	vec3 rock = r1 * LIN(rock_tint) * mix(0.75, 1.2, cl);
	float back = 1.0 - smoothstep(0.12, 0.5, v_front);
	float hard = max(back, bedrock);
	front = mix(front, mix(rock, front * 0.75, 0.3 * (1.0 - bedrock)), hard);
	front_n = mix(front_n, r_n * vec3(1.5, 1.5, 1.0), hard);
	vec3 wall = s * LIN(soil_tint) * mix(0.6, 1.0, bed);
	vec3 col = mix(wall * 0.85, front, w);

	vec3 nn = n;
	nn.xy += front_n.xy * w;
	vec3 side = abs(n.x) > abs(n.y) ? vec3(0.0, s_n.y, s_n.x) : vec3(s_n.x, 0.0, s_n.y);
	nn += side * (1.0 - w) * 2.2;
	nn = normalize(nn);

	// deep in a tunnel, close to its sides, little light comes in
	float shut = mix(1.0, 0.28 + 0.72 * smoothstep(0.42, 0.0, v_occ), back * (1.0 - bedrock));
	float wet = damp * smoothstep(0.45, 0.7, cf * 0.5 + (1.0 - bed) * 0.6);
	col *= mix(1.0, 0.62, wet);
	ALBEDO = OUT(col);
	AO = shut;
	AO_LIGHT_AFFECT = 0.85;
	ROUGHNESS = mix(0.95, 0.45, wet);
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
#endif
}
