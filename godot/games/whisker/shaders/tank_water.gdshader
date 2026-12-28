shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
// The water in the tank, seen through its glass: clear near the front, greener and darker the deeper one looks (by the
// distance to what stands behind), with light dancing down from the surface. Our own shader (CC BY-SA 4.0).

uniform sampler2D t_screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D t_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D t_wave : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.03, 0.2, 0.2);
uniform float top = 5.0;            // the surface's height in the world
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float caustic(vec2 p) {
	vec2 a = texture(t_wave, p * 0.35 + TIME * vec2(0.02, 0.013)).rg;
	vec2 b = texture(t_wave, p * 0.31 - TIME * vec2(0.017, 0.021)).rg;
	return pow(1.0 - clamp(length(a + b - 1.0) * 2.4, 0.0, 1.0), 4.0);
}

void fragment() {
	vec2 n = texture(t_wave, wp.xy * 0.22 + TIME * vec2(0.01, 0.016)).rg - 0.5;
	vec2 uv = SCREEN_UV + n * 0.006;
	float raw = texture(t_depth, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 far = INV_PROJECTION_MATRIX * vec4(vec3(uv, raw) * 2.0 - 1.0, 1.0);
#else
	vec4 far = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0);
#endif
	float thick = clamp(VERTEX.z - far.z / far.w, 0.0, 1.7);
	vec3 seen = textureLod(t_screen, uv, clamp(thick - 0.7, 0.0, 1.0) * 2.0).rgb;
	vec3 hit = (INV_VIEW_MATRIX * vec4(far.xyz / far.w, 1.0)).xyz;
	float below = clamp((top - wp.y) / 4.2, 0.0, 1.0);
	vec3 pass = exp(-thick * vec3(0.62, 0.16, 0.2));
	vec3 col = seen * pass + deep * (1.0 - exp(-thick * 0.32)) * (1.15 - 0.6 * below);
	col += seen * vec3(0.75, 1.0, 0.95) * caustic(vec2(hit.x, hit.z * 1.5 + hit.y * 0.7)) * (1.0 - below * 0.6) * smoothstep(0.75, 1.15, thick) * step(thick, 1.65) * 1.3;   // on the bottom and the back, not on the fish
	float lip = top - 0.06 + n.x * 0.05 - wp.y;                    // the surface seen edge on: a bright line, a dark one under it
	col = mix(col, vec3(0.62, 0.8, 0.78), smoothstep(0.022, 0.008, abs(lip)) * (0.25 + 0.5 * texture(t_wave, vec2(wp.x * 0.13 + TIME * 0.01, 0.4)).r));
	col *= 1.0 - 0.35 * smoothstep(0.05, 0.0, abs(lip - 0.07));
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.12;
}
