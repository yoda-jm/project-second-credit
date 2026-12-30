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
// Cloth and leather laid by the resting place (UV: x, z; UV2: y, how much it bunches), so it does not swim as he moves.
// Worn pale on the folds, brown with earth at the knees, seat and hem.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 mean = vec3(0.1);      // the scan's own colour (linear)
uniform vec3 tint : source_color = vec3(0.5);
uniform float tiles = 5.0;
uniform float bump = 1.0;
uniform float fade = 0.5;
uniform float mud = 0.5;
uniform vec3 mud_col : source_color = vec3(0.33, 0.24, 0.16);
uniform float rough = 0.95;
uniform float sheen = 0.25;
uniform float tweed = 0.0;           // a herringbone woven in
varying vec3 r;
varying float fold;
void vertex() { r = vec3(UV.x, UV.y, UV2.x); fold = UV2.y; }
void fragment() {
	vec3 rn = normalize(cross(dFdx(r), dFdy(r)) + 1e-9);
	vec3 w = pow(abs(rn), vec3(4.0)); w /= w.x + w.y + w.z;
	vec2 a = r.xy * tiles, b = r.zy * tiles, c = r.xz * tiles;
	vec3 t = LIN(texture(t_col, a).rgb) * w.z + LIN(texture(t_col, b).rgb) * w.x + LIN(texture(t_col, c).rgb) * w.y;
	vec3 n = texture(t_nrm, a).rgb * w.z + texture(t_nrm, b).rgb * w.x + texture(t_nrm, c).rgb * w.y;
	n = n * 2.0 - 1.0;
	float cl = texture(t_clouds, r.xy * 1.3 + r.z).r;
	float cf = texture(t_clouds, r.xy * 4.1 + r.z * 2.0 + 0.3).r;
	vec3 col = t / mean * LIN(tint);
	vec2 h = vec2(rn.z * rn.z > rn.x * rn.x ? r.x : r.z, r.y) * 88.0;      // chevrons, 11 mm wide
	float z = abs(fract(h.x) - 0.5) * 2.0;
	float line = smoothstep(0.25, 0.75, abs(fract(h.y * 3.0 + z * 1.6) - 0.5) * 2.0);
	float seen = 1.0 - smoothstep(0.15, 0.6, fwidth(h.y * 3.0));
	col *= 1.0 + tweed * ((line - 0.5) * 1.1 * seen + (cf - 0.5) * 0.7);
	col *= 0.80 + 0.40 * cl;
	float worn = clamp((cf - 0.5) * 0.9 + fold * 0.5, 0.0, 1.0) * fade;
	col = mix(col, vec3(dot(col, vec3(0.33))) * 1.7 + LIN(tint) * 0.5, worn * 0.7);
	float knee = exp(-pow((r.y - 0.49 + (cl - 0.5) * 0.2) / 0.075, 2.0)) * smoothstep(0.02, -0.05, r.z);
	float hem = smoothstep(0.34, 0.1, r.y + (cl - 0.5) * 0.3);
	float dirt = clamp((knee * 1.1 + hem * 1.2 + 0.22) * (0.25 + 1.0 * cf * cf) , 0.0, 1.0) * mud;
	col = mix(col, LIN(mud_col) * (0.6 + 0.8 * cf), dirt);
	col *= FRONT_FACING ? 1.0 : 0.12;          // the inside of a sleeve is dark
	ALBEDO = OUT(col);
	vec2 cu = r.xy * vec2(0.62, 0.40) + r.z * 0.35;
	float cx = texture(t_clouds, cu).g, dx = texture(t_clouds, cu + vec2(0.006, 0.0)).g, dy = texture(t_clouds, cu + vec2(0.0, 0.006)).g;
	n.xy += vec2(cx - dx, cx - dy) * (0.16 + 0.45 * fold) * (0.4 + tweed);            // creases pressed in by wear
	vec3 N = normalize(NORMAL);
	NORMAL = normalize(N + (vec3(1.0, 0.0, 0.0) * n.x + vec3(0.0, 1.0, 0.0) * n.y) * bump * 0.6);
	ROUGHNESS = mix(rough, 1.0, dirt);
	SPECULAR = 0.3;
	RIM = sheen * 0.25 * (1.0 - dirt);
	RIM_TINT = 0.8;
}
