shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_disabled;
// Fur: the same skinned body drawn again and again, each time a little further out, keeping only the strands that reach
// that far (art/textures/strands.png). Strands lean along the body and hang; roots sit in the shade of the others and tips
// catch the light. The coat's colours are the model's own vertex colours. Our own shader (CC BY-SA 4.0).

uniform float shell = 0.0;                 // 0 at the skin, 1 at the longest tips
uniform float len = 0.02;                  // the longest strand, in the model's metres
uniform float density = 9.0;               // tiles of the strand map per metre
uniform vec3 lay = vec3(0.0, -0.35, -0.75); // how strands lean, in the model's space (it faces +Z)
uniform sampler2D t_strand : filter_linear_mipmap, repeat_enable;
varying vec3 op;
varying vec3 on;
varying vec4 tint;

void vertex() {
	op = VERTEX;
	on = NORMAL;
	vec3 along = lay - NORMAL * dot(lay, NORMAL);
	float face = smoothstep(0.2, 0.34, VERTEX.z);   // short on the face and the paws
	float paw = 1.0 - smoothstep(0.02, 0.09, VERTEX.y);
	float l = len * mix(1.0, 0.38, max(face, paw));
	VERTEX += (NORMAL * shell + along * shell * shell * 0.9) * l;
	tint = COLOR;
}

float strand(vec2 u) {
	return texture(t_strand, u).r;
}

void fragment() {
	vec3 w = pow(abs(normalize(on + vec3(1e-5))), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = op * density;
	vec3 wander = texture(t_strand, p.xy * 0.13 + p.z * 0.07).gbr - 0.5;
	p += wander * shell * 0.12;
	float s = w.x > max(w.y, w.z) ? strand(p.zy) : (w.y > w.z ? strand(p.xz) : strand(p.xy));
	if (shell > 0.0 && s < 0.12 + shell * 0.72) {
		discard;
	}
	vec3 c = pow(clamp(tint.rgb, vec3(0.001), vec3(1.0)), vec3(1.15));   // (multisampling can carry a colour past its ends)
	float grain = 0.8 + 0.45 * texture(t_strand, p.xy * 0.31 + p.zz * 0.17).g;
	ALBEDO = c * grain * mix(0.3, 1.12, sqrt(max(shell, 0.0)));
	ROUGHNESS = 1.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.0);
	BACKLIGHT = c * 0.35 * shell * (0.5 + fres);
	AO = mix(0.45, 1.0, shell);
	AO_LIGHT_AFFECT = 0.4;
}
