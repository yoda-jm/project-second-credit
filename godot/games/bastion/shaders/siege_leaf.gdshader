shader_type spatial;
// Scanned leaves: cut out, lit from both sides, a little light coming through, a breath of wind. Ours (CC BY-SA 4.0).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.02;
uniform vec3 mid = vec3(0.0);            // the crown: its middle and half size, so that its heart is dark
uniform vec3 half_size = vec3(0.0);
varying float shade;
varying float high;
varying vec3 turned;
varying vec3 own;                      // no two trees quite the same green
uniform float autumn = 0.0;            // each tree turns its own gold, rust or red
uniform float snow = 0.0;              // lies on what faces up

void vertex() {
	shade = 1.0;
	high = NORMAL.y;
	float r = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9898, 78.233))) * 43758.5);
	turned = mix(vec3(0.62, 0.3, 0.035), mix(vec3(0.5, 0.11, 0.03), vec3(0.42, 0.36, 0.06), step(0.6, r)), step(0.35, r));
	own = mix(vec3(1.0, 1.0, 0.75), vec3(0.72, 0.92, 0.85), fract(r * 7.3)) * mix(0.7, 1.12, fract(r * 13.7));
	if (half_size.x > 0.0) {
		vec3 q = (VERTEX - mid) / half_size;
		shade = mix(0.68, 1.3, smoothstep(0.45, 1.02, length(q))) * mix(0.75, 1.0, smoothstep(-0.9, 0.3, q.y));
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.8 + w.z * 0.6;
	float k = sway * clamp(VERTEX.y * 2.0, 0.0, 1.0);
	VERTEX.x += (sin(t) + 0.4 * sin(t * 2.7 + w.y * 3.0)) * k;
	VERTEX.z += (cos(t * 0.8) + 0.4 * sin(t * 3.1 + w.x * 5.0)) * k * 0.7;
}

void fragment() {
	vec4 c = texture(leaf, UV, -0.7);
	vec2 px = fwidth(UV * vec2(textureSize(leaf, 0)));
	float far = clamp(log2(max(max(px.x, px.y), 1.0)) * 0.3, 0.0, 1.0);        // small leaves blur into felt: keep their gaps and their contrast
	c.a = clamp((c.a - 0.5) * mix(1.0, 1.6, far) + mix(0.5, 0.36, far), 0.0, 1.0);
	float l = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	vec3 col = c.rgb * tint * COLOR.rgb * shade * (half_size.x > 0.0 ? clamp(0.45 + l * 5.5, 0.5, 1.6) : 0.72);
	col *= half_size.x > 0.0 ? own : vec3(1.0);
	col = mix(col, turned * (0.35 + l * 5.0) * shade, autumn * 0.85);
	col = mix(col, vec3(0.75, 0.78, 0.82), snow * smoothstep(0.1, 0.7, high) * smoothstep(0.05, 0.12, l + 0.04));
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.78) * 1.15;
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // the crown's own shape decides, not the card's side
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	BACKLIGHT = col * 0.15;
	ALBEDO = col * 0.7;
#else
	BACKLIGHT = col * 0.9;
#endif
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}
