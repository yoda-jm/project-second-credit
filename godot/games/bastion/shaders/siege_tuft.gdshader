shader_type spatial;
// Static grass: tufts of fibres standing on the turf, each lot its own green or straw, bending in a breath of wind.
render_mode cull_disabled;
uniform sampler2D grass_col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
varying float up;
varying vec3 tone;

void vertex() {
	up = UV.y;
	vec2 w = MODEL_MATRIX[3].xz;
	float mid = textureLod(cloud, w * 0.12 + 0.2, 0.0).r;
	float big = textureLod(cloud, w * 0.023, 0.0).r;
	float r = fract(sin(dot(w, vec2(12.9898, 78.233))) * 43758.5);
	vec3 turf = textureLod(grass_col, w * 0.085, 4.0).rgb;             // rooted in the turf's own colour (as in siege_ground)
	float l = dot(turf, vec3(0.3, 0.55, 0.15));
	tone = mix(turf * vec3(0.8, 0.95, 0.72), vec3(0.3, 0.42, 0.13) * l * 2.6, 0.7);
	tone = mix(tone, l * vec3(1.5, 1.2, 0.6), clamp(0.6 * smoothstep(0.5, 0.7, big) + (r - 0.7) * 1.2, 0.0, 0.8)) * (0.75 + 0.5 * mid) * (0.85 + 0.4 * r);
	VERTEX.x += sin(TIME * 1.6 + w.x * 0.9 + w.y * 0.5) * 0.012 * up;
}

void fragment() {
	float up_ = clamp(up, 0.0, 1.0);           // (multisampling reads past the edge of a blade)
	ALBEDO = max(tone, vec3(0.0)) * mix(0.5, 1.35, up_);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);     // lit as the turf it stands on
	BACKLIGHT = max(tone, vec3(0.0)) * 0.6 * up_;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
