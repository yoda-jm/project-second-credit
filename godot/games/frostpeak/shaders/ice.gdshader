shader_type spatial;
// Rink ice after a morning's racing: clear and grey-blue under a shaved white bloom, cut by blades along the lanes (scanned
// scratches turned with the travel), snow dust in the cuts, and long soft reflections of the stands and the sky.

uniform vec3 tint : source_color = vec3(0.60, 0.69, 0.76);
uniform vec3 milk : source_color = vec3(0.83, 0.87, 0.91);
uniform float scratches = 1.0;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;     // R scratches
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_packed : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 turn(vec2 p, float a) {
	return vec2(p.x * cos(a) + p.y * sin(a), -p.x * sin(a) + p.y * cos(a));
}

void fragment() {
	vec2 p = wpos.xz;
	// lanes run along x on the straights and round the centres of the curves: along the travel, across it
	vec2 c = vec2(sign(p.x) * 50.0, 0.0);
	vec2 q = abs(p.x) > 50.0 ? vec2(atan(p.y - c.y, (p.x - c.x) * sign(p.x)) * 25.0 * sign(p.x), length(p - c)) : p;
	float a = texture(t_detail, vec2(q.x * 0.05, q.y * 0.42)).r;
	float b = texture(t_detail, turn(q, 0.16) * vec2(0.11, 0.7) + 0.3).r;
	float d = texture(t_detail, turn(q, -0.35) * vec2(0.3, 0.9) + 0.7).r;
	float cut = clamp((smoothstep(0.35, 0.8, a) + smoothstep(0.4, 0.85, b) * 0.8 + smoothstep(0.45, 0.9, d) * 0.5) * scratches, 0.0, 1.0);
	float broad = texture(t_cloud, p / 46.0).r;
	float fine = texture(t_cloud, q * vec2(0.03, 0.16)).r;
	vec3 grain = texture(t_packed, p * 0.6).rgb;
	float bloom = smoothstep(0.25, 0.85, broad * 0.55 + fine * 0.55) * 0.5;
	bloom = clamp(bloom + (grain.b - 0.5) * 0.35, 0.0, 1.0);
	vec3 col = mix(tint, milk, bloom);
	// each stroke of a blade: a hair-thin bright arc, slanting out of the lane
	float arcs = 0.0;
	for (int i = 0; i < 3; i++) {
		float an = (i == 0 ? 0.10 : (i == 1 ? -0.13 : 0.22));
		vec2 r = turn(q, an) * vec2(0.09, 1.7) + float(i) * 0.37;
		float id = floor(r.y);
		float off = fract(sin(id * 12.9898 + float(i) * 7.0) * 43758.5);
		float y = fract(r.y) - 0.15 - 0.7 * off - 0.12 * sin((fract(r.x + off) - 0.5) * 3.1);
		float w = max(fwidth(r.y), 0.012);
		arcs = max(arcs, (1.0 - smoothstep(w * 0.5, w * 1.5, abs(y))) * min(1.0, 0.012 / w * 1.6) * step(0.3, off) * smoothstep(0.0, 0.1, fract(r.x + off)) * smoothstep(1.0, 0.75, fract(r.x + off)));
	}
	cut = max(cut * 0.75, arcs);
	col = mix(col, vec3(0.93, 0.95, 0.97), cut * 0.5);
	ALBEDO = col * 0.86;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	SPECULAR = 0.38;
	ROUGHNESS = clamp(0.09 + 0.2 * bloom + 0.45 * cut + 0.1 * fine - 0.05 * fres, 0.04, 1.0);
	vec2 s = (texture(t_packed, p * 0.23).rg - 0.5) * 0.035 + (grain.rg - 0.5) * 0.03 * (1.0 + cut * 3.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-s.x, 1.0, -s.y)), 0.0)).xyz);
}

// The lamp's own mirror image is spread by the scarred surface into a broad glitter path, never a burnt slab.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(clamp(dot(NORMAL, h), 0.0, 1.0), mix(700.0, 60.0, clamp(ROUGHNESS * 1.7, 0.0, 1.0)));
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += s * f * ATTENUATION * LIGHT_COLOR * mix(1.6, 0.04, clamp(ROUGHNESS * 2.0, 0.0, 1.0));
}
