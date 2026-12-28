shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// A small animal in its own photographed colours. Fish and eels bend from the head to the tail as they swim (the model faces
// -X and is about a metre long); its fins
// are pet_fin.gdshader. Our own shader (CC BY-SA 4.0).

uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 dye = vec3(1.0);
uniform float swim = 0.0;           // how far the tail swings
uniform float waves = 5.0;          // waves along the body
uniform float speed = 7.0;
uniform float rise = 0.0;           // how much of the swing is up and down
uniform float rough = 0.6;
uniform float sheen = 0.0;          // the shine of scales

void vertex() {
	float k = clamp((VERTEX.x + 0.45) / 0.9, 0.0, 1.0);
	float a = waves * VERTEX.x - TIME * speed;
	float s = swim * k * k;
	VERTEX.z += s * sin(a);
	VERTEX.y += rise * s * sin(a + 0.8);
	NORMAL.x -= NORMAL.z * s * waves * cos(a);
	TANGENT.z += TANGENT.x * s * waves * cos(a);
}

void fragment() {
	vec4 c = texture(t_col, UV);
	vec3 col = c.rgb * dye;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL_MAP = texture(t_nrm, UV).rgb;
	METALLIC = sheen * 0.3;
	RIM = 0.15 + 0.3 * sheen;
	RIM_TINT = 0.5;
}
