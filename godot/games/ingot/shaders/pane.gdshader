shader_type spatial;
render_mode unshaded, cull_disabled;
// The Compatibility renderer hands colours over as they are on the screen, not as light: there they are turned into light
// on the way in and back on the way out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(max(c, vec3(0.0)), vec3(2.2))
#define ART(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ART(c) (c)
#endif
// Old glass with the moonlit night behind it: grime at the bars, panes that each lean a little. CC BY-SA 4.0.
uniform sampler2D t_clouds : filter_linear_mipmap, repeat_enable;
uniform sampler2D t_sky : source_color, filter_linear_mipmap;
uniform float power = 0.20;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 cell = vec2(UV.x * 4.0, UV.y * 4.6);
	vec2 f = fract(cell), id = floor(cell);
	float h = fract(sin(dot(id + floor(wp.xy * 0.2), vec2(12.9, 78.2))) * 43758.5);
	vec3 a = texture(t_clouds, wp.xy * 0.35 + h).rgb, b = texture(t_clouds, wp.xy * 1.9 + h * 3.0).rgb;
	float rim = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	vec2 look = vec2(fract(wp.x * 0.037 + 0.13) * 0.55 + 0.2, 0.0) + (UV - 0.5) * vec2(0.22, 0.30) + (vec2(h, fract(h * 7.0)) - 0.5) * 0.035 + (b.rg - 0.5) * 0.02;
	vec3 sky = LIN(textureLod(t_sky, vec2(look.x, 0.76 + look.y), 2.0).rgb);
	sky = mix(vec3(dot(sky, vec3(0.33))), sky, 0.7) * (0.7 + 0.5 * h);
	float grime = clamp(smoothstep(0.22, 0.0, rim) * 0.7 + smoothstep(0.45, 0.9, a.g * 0.6 + b.g * 0.4) * 0.6, 0.0, 1.0);
	ALBEDO = ART(mix(sky, sky * vec3(0.35, 0.33, 0.28), grime) * power);
}
