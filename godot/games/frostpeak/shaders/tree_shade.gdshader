shader_type spatial;
// The shadow of a spruce too far off for the shadow map: its photograph laid on the snow, away from the sun, bent over the
// ground's rise and fall (custom: how much higher the ground lies a quarter, half, three quarters and all the way along).
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D t_col : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 away = vec3(1.0, 0.0, 0.0);   // where shadows fall, level
uniform float stretch = 2.7;               // their length for a height of 1
uniform vec3 dark : source_color = vec3(0.73, 0.755, 0.795);
varying flat float row;
varying float fade;
varying flat float share;

void vertex() {
	share = COLOR.r;
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = length(MODEL_MATRIX[1].xyz);
	float t = 1.0 - UV.y;
	float h = 11.5 * k;
	row = floor(fract(o.x * 0.37 + o.z * 0.71) * 3.99) * 2.0;
	vec4 g = INSTANCE_CUSTOM;
	float y = t < 0.25 ? mix(0.0, g.r, t * 4.0) : (t < 0.5 ? mix(g.r, g.g, t * 4.0 - 1.0) : (t < 0.75 ? mix(g.g, g.b, t * 4.0 - 2.0) : mix(g.b, g.a, t * 4.0 - 3.0)));
	vec3 w = o + away * (t * h * stretch - 0.4) + vec3(away.z, 0.0, -away.x) * (UV.x - 0.5) * h * 0.52 + vec3(0.0, y + 0.12, 0.0);
	float dist = distance(w, INV_VIEW_MATRIX[3].xyz);
	w += normalize(INV_VIEW_MATRIX[3].xyz - w) * dist * 0.004;
	fade = 1.0 - smoothstep(700.0, 1600.0, dist) * 0.5;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (vec2(0.0, row) + clamp(UV, vec2(0.02), vec2(0.98))) / 8.0;
	float a = smoothstep(0.1, 0.75, textureLod(t_col, uv, 1.5 + 2.5 * (1.0 - UV.y)).a);
	a = max(a, smoothstep(0.9, 1.0, UV.y) * smoothstep(0.42, 0.1, abs(UV.x - 0.5)) * 0.7);
	ALBEDO = pow(mix(vec3(1.0), dark, a * fade), vec3(share));     // where shadows pile up each one gives less
}
