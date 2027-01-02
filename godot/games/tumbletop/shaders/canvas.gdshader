shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// The backcloth: rays, a low sky and far hills brushed on old canvas.
uniform sampler2D t_cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap, repeat_enable;
uniform vec3 high : source_color; uniform vec3 low : source_color; uniform vec3 ray : source_color; uniform vec3 hill : source_color;
uniform vec2 sun = vec2(0.0, 0.0);
uniform float turn = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xy; }
void fragment() {
	float cloth = dot(texture(t_cloth, p * 0.28).rgb, vec3(0.33)) / 0.45;
	vec3 blot = texture(t_detail, p * 0.045).rgb;
	vec2 d = p - sun; float a = atan(d.y, d.x) + turn;
	float w = fwidth(a * 14.0 / 6.2831) + 0.004; float s = abs(fract(a * 14.0 / 6.2831) - 0.5) * 2.0;
	vec3 sky = mix(low, high, smoothstep(-5.0, 7.0, p.y + 1.2 * blot.b));
	vec3 c = mix(sky, mix(ray, sky, 0.25), smoothstep(0.5 - w * 2.0, 0.5 + w * 2.0, s) * smoothstep(17.0, 3.0, length(d)));
	for (int i = 0; i < 3; i++) {
		float f = float(i), h = -3.0 - 1.1 * f + 0.9 * sin(p.x * (0.33 + 0.11 * f) + f * 2.1) + 0.35 * sin(p.x * (0.9 + 0.2 * f) + f);
		float in_ = smoothstep(0.03, -0.03, p.y - h);
		c = mix(c, mix(hill * 1.5, hill, f * 0.5) * (1.0 - 0.25 * smoothstep(0.0, -1.6, p.y - h)), in_);
		c = mix(c, hill * 0.35, smoothstep(0.05, 0.02, abs(p.y - h)) * 0.6);
	}
	ALBEDO = c * mix(0.75, 1.1, clamp(cloth * 0.7, 0.0, 1.0)) * mix(0.82, 1.05, blot.b);
	ROUGHNESS = 1.0;
}
