shader_type spatial;
// A scanned object: its own pictures, brought to a chosen brightness and colour, with the cave's dust on what faces up.
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gain = 1.0;
uniform float saturation = 1.0;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform vec2 rough = vec2(0.0, 1.0);   // the scan's roughness, from and to
uniform float dust = 0.0;
uniform vec3 dust_col : source_color = vec3(0.3, 0.22, 0.15);

uniform sampler2D t_grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain = 0.0;       // finer grain than the scan holds, from a tiling one laid by the object's own place
uniform float grain_scale = 1.0;
varying vec3 op;
varying vec3 on;
varying vec3 wn;
varying vec3 wp;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(t_col, UV).rgb;
	vec3 a = texture(t_arm, UV).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, saturation) * gain * tint * COLOR.rgb;
	if (grain > 0.0) {
		vec3 w = pow(abs(normalize(on)), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 t = texture(t_grain, op.xy * grain_scale).rgb * w.z + texture(t_grain, op.zy * grain_scale).rgb * w.x + texture(t_grain, op.xz * grain_scale).rgb * w.y;
		c *= mix(1.0, clamp(dot(t, vec3(0.4, 0.4, 0.2)) / 0.16, 0.25, 2.2), grain);
	}
	NORMAL_MAP = texture(t_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	float cl = texture(t_cloud, UV * 1.7).r;
	float d = clamp(smoothstep(0.1, 0.9, wn.y + (cl - 0.5) * 0.9) * 0.75 + smoothstep(0.62, 0.8, cl) * 0.35, 0.0, 1.0) * dust;
	ALBEDO = mix(c, dust_col * (0.7 + 0.6 * cl), d);
	METALLIC = a.b * metal * (1.0 - d);
	ROUGHNESS = mix(mix(rough.x, rough.y, a.g), 0.95, d);
	AO = a.r;
	AO_LIGHT_AFFECT = 0.4;
	SPECULAR = 0.4;
}
