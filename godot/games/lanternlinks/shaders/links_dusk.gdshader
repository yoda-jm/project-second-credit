shader_type spatial;
// The park all round: one photographed dusk (Poly Haven, CC0), graded along the evening from golden light to night, when
// the stars and the moon come out behind its trees. Ours (CC BY-SA 4.0).
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform sampler2D view : source_color, filter_linear_mipmap, repeat_enable;
uniform float turn = 0.0;
uniform vec3 gain = vec3(1.0);
uniform vec3 land = vec3(1.0);
uniform vec3 sun_dir = vec3(0.0, 0.1, 1.0);
uniform vec3 glow = vec3(0.0);
uniform float stars = 0.0;
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.84);
varying vec3 dir;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831853 + 0.5 + turn, acos(clamp(d.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = textureLod(view, uv, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float sky = smoothstep(0.1, 0.24, l) * smoothstep(-0.01, 0.03, d.y);
	c = mix(c * land, c * gain, sky);
	float s = max(dot(d, normalize(sun_dir)), 0.0);
	c += glow * (pow(s, 6.0) * 0.35 + pow(s, 60.0) * 0.8) * mix(0.25, 1.0, sky);
	if (stars > 0.0) {
		vec2 g = vec2(uv.x * 420.0, uv.y * 210.0);
		vec2 i = floor(g);
		float h = hash(i);
		vec2 o = vec2(hash(i + 3.1), hash(i + 7.7)) * 0.7 + 0.15;
		float st = smoothstep(0.1, 0.0, length(fract(g) - o)) * step(0.955, h) * (0.3 + 0.7 * hash(i + 1.7));
		c += vec3(0.8, 0.88, 1.0) * st * stars * sky * smoothstep(0.05, 0.4, d.y);
		vec3 md = normalize(moon_dir);
		float m = acos(clamp(dot(d, md), -1.0, 1.0));
		float disc = smoothstep(0.0175, 0.0165, m);
		vec3 mx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(d - md, mx), (d - md).y) * 60.0;
		float mare = 0.72 + 0.28 * smoothstep(0.3, 0.7, 0.5 + 0.3 * sin(q.x * 5.0 + 1.0) * cos(q.y * 4.0) + 0.25 * sin(q.x * 9.0 - q.y * 7.0));
		c = mix(c, vec3(1.5, 1.46, 1.35) * mare, disc * stars * sky);
		c += vec3(0.35, 0.42, 0.6) * exp(-m * 14.0) * 0.35 * stars * sky;
	}
	ALBEDO = c;
}
