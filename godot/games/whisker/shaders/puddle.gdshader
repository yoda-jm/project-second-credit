shader_type spatial;
// Rain left between the cobbles: water in the joints first, over the stones where it is deepest, with a damp margin.
// Opaque where there is water, so that the screen-space reflections show in it. Our own shader (CC BY-SA 4.0).

uniform sampler2D t_cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D t_stone : repeat_enable, filter_linear_mipmap_anisotropic;    // the cobbles' roughness: high on the joints
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	float deep = 1.0 - r + (texture(t_cloud, wp.xz * 0.23).r - 0.5) * 1.3 + (texture(t_stone, wp.xz * 0.5).r - 0.5) * 0.5;
	if (deep < 0.3 || r > 0.98) {
		discard;
	}
	float k = smoothstep(0.3, 0.5, deep);
	ALBEDO = mix(vec3(0.06, 0.052, 0.045), vec3(0.022, 0.024, 0.03), k);
	ROUGHNESS = mix(0.3, 0.03, k);
	SPECULAR = 0.8;
}
