shader_type spatial;
// Bastion Coast's island: one flat grid shaped by the map. `field` holds the land (r, softly blurred: the coast is where
// it thins out), rocks (g), the wide shallows (b) and the trodden ways (a). `zone` is the ground a wall closes (a), in its
// owner's colour; `scars` is where shot has landed. Grass, rock, sand and paving are CC0 scans. Ours (CC BY-SA 4.0).
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D zone : filter_linear, repeat_disable;
uniform sampler2D scars : filter_linear, repeat_disable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 map_size = vec2(40.0, 28.0);
uniform float land_h = 0.35;
uniform float pulse = 0.0;          // a yard has just been closed
uniform float versus = 0.0;
varying vec3 w;
varying float g_;                   // how far inland (0.22 and more: the level ground you build on)

vec4 at(vec2 p) { return textureLod(field, (p + 0.5) / map_size, 0.0); }

float high(vec2 p) {
	vec4 f = at(p);
	float g = f.r;
	float crag = smoothstep(0.5, 0.6, textureLod(cloud, p * 0.055 + 0.3, 0.0).r);     // here a beach, there a low cliff
	float up = mix(smoothstep(0.0, 0.22, g), smoothstep(0.07, 0.17, g), crag);
	float h = mix(-0.55, land_h, up);
	float lump = textureLod(cloud, p * 0.45, 0.0).r;
	h += f.g * (0.12 + 0.5 * lump * lump) + (lump - 0.5) * 0.14 * crag * up * (1.0 - smoothstep(0.2, 0.3, g));
	return h;
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w.xz;
	float h = high(p);
	float e = 0.09;
	float dx = high(p + vec2(e, 0.0)) - high(p - vec2(e, 0.0));
	float dz = high(p + vec2(0.0, e)) - high(p - vec2(0.0, e));
	VERTEX.y += h;
	w.y = h;
	g_ = at(p).r;
	// the ground you build on is level: its swells and hollows are only in how it takes the light
	float s = 0.35;
	vec2 b = p * 0.052 + 0.6;
	float gx = textureLod(cloud, b + vec2(s * 0.052, 0.0), 2.0).r - textureLod(cloud, b - vec2(s * 0.052, 0.0), 2.0).r;
	float gz = textureLod(cloud, b + vec2(0.0, s * 0.052), 2.0).r - textureLod(cloud, b - vec2(0.0, s * 0.052), 2.0).r;
	float open = 1.0 - smoothstep(0.1, 0.5, textureLod(zone, (p + 0.5) / map_size, 0.0).a);
	NORMAL = normalize(vec3(-dx, 2.0 * e, -dz) + vec3(-gx, 0.0, -gz) * 0.17 * open);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

vec3 twice(sampler2D t, vec2 p, float m) {
	return mix(texture(t, p).rgb, texture(t, vec2(-p.y, p.x) * 0.83 + 0.37).rgb, m);
}

void fragment() {
	vec2 p = w.xz;
	vec4 f = at(p);
	float big = texture(cloud, p * 0.023).r;
	float mid = texture(cloud, p * 0.12 + 0.2).r;
	float fine = texture(cloud, p * 0.9).r;
	float m = smoothstep(0.42, 0.58, big * 0.6 + mid * 0.4);
	// the moor
	vec3 col = twice(grass_col, p * 0.085, m);
	float l = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 green = vec3(0.3, 0.42, 0.13) * l * 2.6;
	col = mix(col * vec3(0.8, 0.95, 0.72), green, 0.55 + 0.3 * smoothstep(0.35, 0.65, mid));
	col = mix(col, l * vec3(1.3, 1.02, 0.5), 0.55 * smoothstep(0.52, 0.72, big * 0.5 + texture(cloud, p.yx * 0.06).r * 0.5));    // summer has dried it here and there
	col *= 0.62 + 0.55 * mid + 0.3 * (fine - 0.5);
	float blade = dot(texture(grass_col, p.yx * 0.31, -0.7).rgb, vec3(0.33)) * 0.6 + dot(texture(grass_col, p * 1.37 + 0.3).rgb, vec3(0.33)) * 0.4;
	col *= clamp(0.1 + blade * 3.1, 0.5, 1.7);                      // close to, the pile of the turf
	vec3 nm = mix(twice(grass_nrm, p * 0.085, 0.0), texture(grass_nrm, p.yx * 0.61).rgb, 0.6);
	float bump = 1.7;
	float rough = 0.95;
	// earth: the ways between the castles, and where the turf breaks at the shore
	vec3 sand = texture(sand_col, p * 0.23).rgb;
	vec3 earth = sand * vec3(0.72, 0.56, 0.4) * (0.7 + 0.5 * mid);
	float way = smoothstep(0.42, 0.62, f.a + (mid - 0.5) * 0.5 + (fine - 0.5) * 0.25);
	float turf_end = 1.0 - smoothstep(0.2, 0.31, g_ + (mid - 0.5) * 0.1 + (fine - 0.5) * 0.05);
	col = mix(col, earth, max(way * 0.85, turf_end));
	nm = mix(nm, texture(sand_nrm, p * 0.23).rgb, max(way, turf_end));
	// rock: the crags, and the steep side of the low cliffs
	float steep = 1.0 - clamp(normalize(cross(dFdy(w), dFdx(w))).y, 0.0, 1.0);
	vec3 face = abs(normalize(cross(dFdy(w), dFdx(w))));
	vec2 wall = (face.x > face.z ? vec2(w.z, -w.y) : vec2(w.x, -w.y)) * 0.3;      // a cliff takes the scan from the side
	float cliff = smoothstep(0.2, 0.4, steep);
	vec3 rk = mix(texture(rock_col, p * 0.17).rgb, texture(rock_col, wall).rgb, cliff);
	rk = mix(vec3(dot(rk, vec3(0.33))), rk, 0.45) * vec3(1.02, 0.96, 0.86) * mix(1.0, 0.6 + 0.8 * texture(cloud, wall * 3.0).r, cliff);
	float rocky = max(smoothstep(0.25, 0.6, f.g + (fine - 0.5) * 0.3), smoothstep(0.24, 0.42, steep + (fine - 0.5) * 0.15) * turf_end);
	// the beach
	float beach = (1.0 - smoothstep(0.13, 0.2, g_ + (mid - 0.5) * 0.06)) * (1.0 - smoothstep(0.2, 0.4, steep));
	col = mix(col, sand * vec3(1.18, 1.05, 0.86) * (0.8 + 0.4 * mid), beach);
	col = mix(col, rk * (0.75 + 0.5 * mid), rocky);
	nm = mix(nm, texture(rock_nrm, p * 0.17).rgb, rocky);
	bump = mix(bump, 1.8 * (1.0 - cliff), rocky);
	// closed by walls: a paved yard
	vec4 z = texture(zone, (p + 0.5) / map_size);
	float yard = smoothstep(0.42, 0.56, z.a + (mid - 0.5) * 0.12 + (fine - 0.5) * 0.1) * (1.0 - rocky);
	vec3 pave = texture(court_col, p * 0.34).rgb;
	pave = mix(vec3(dot(pave, vec3(0.33))), pave, 0.45) * vec3(2.0, 1.82, 1.52) * (0.72 + 0.5 * mid);
	float moss = smoothstep(0.56, 0.72, mid * 0.6 + fine * 0.4);
	pave = mix(pave, green * 0.9, moss * 0.55);
	vec3 own = z.rgb / max(z.a, 0.01);
	pave = mix(pave, pave * own * 2.2, versus * 0.75);
	col = mix(col, pave, yard);
	nm = mix(nm, texture(court_nrm, p * 0.34).rgb, yard);
	rough = mix(rough, 0.72, yard);
	// scorched
	float s = texture(scars, (p + 0.5) / map_size).r;
	s = smoothstep(0.25, 0.75, s + (fine - 0.5) * 0.5 * step(0.02, s));
	col *= mix(vec3(1.0), vec3(0.2, 0.18, 0.17), s * 0.85);
	// wet where the sea reaches
	float wet = 1.0 - smoothstep(0.03, 0.16, w.y + (mid - 0.5) * 0.08);
	col *= mix(1.0, 0.38, wet);
	rough = mix(rough, mix(0.3, 0.6, cliff), wet * 0.9);
	ALBEDO = col;
	EMISSION = yard * pulse * mix(vec3(0.9, 0.62, 0.25), own, versus) * 0.5;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = bump * (1.0 - 0.6 * wet);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, mix(0.5, 0.25, cliff), wet);
}
