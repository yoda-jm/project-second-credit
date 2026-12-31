// Inkstorm: the map that lies under the ink: its heights, and how they are engraved and tinted. The land that is claimed
// (land.gdshader) and the ink over the rest (ink.gdshader) both read it. CC BY-SA 4.0.
uniform sampler2D t_high : filter_linear, repeat_disable;              // the heights of this land, 0..1
uniform sampler2D t_paper : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_paper_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rose : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sea = 0.42;
uniform vec3 rose_at = vec3(0.0, 0.0, 1.1);                            // x, z, radius
uniform vec3 paper_col : source_color = vec3(0.86, 0.75, 0.55);
uniform vec3 sea_col : source_color = vec3(0.42, 0.62, 0.62);
uniform vec3 low_col : source_color = vec3(0.62, 0.70, 0.38);
uniform vec3 high_col : source_color = vec3(0.76, 0.56, 0.34);
uniform vec3 peak_col : source_color = vec3(0.93, 0.89, 0.80);
const vec2 BOARD = vec2(12.8, 9.6);
const float SEA_Y = 0.075;

float high(vec2 w) { return texture(t_high, w / BOARD + 0.5).r; }
vec3 slope(vec2 w) {                                                     // the height, and how it changes with x and z
	const float e = 0.05;
	return vec3(high(w), (high(w + vec2(e, 0.0)) - high(w - vec2(e, 0.0))) / (2.0 * e), (high(w + vec2(0.0, e)) - high(w - vec2(0.0, e))) / (2.0 * e));
}
float relief(float h) { return h < sea ? SEA_Y : SEA_Y + 0.02 * smoothstep(0.0, 0.012, h - sea) + pow((h - sea) / (1.0 - sea), 1.25) * 0.72; }

// ink on a line d away from here (in world units), w wide, that fades instead of flickering when it gets finer than a pixel
float stroke(float d, float w, float px) { return smoothstep(w + px, w - px * 0.5, abs(d)) * min(1.0, w / px * 1.2); }

// What is engraved here: x the ink, y the red ink.
vec2 engraved(vec2 w, vec3 s) {
	float px = max(length(fwidth(w)) * 0.5, 0.0008);
	float g = max(length(s.yz), 0.02);
	float off = (s.x - sea) / g;                                           // about how far the shore is
	float ink = 0.0;
	float red = 0.0;
	float shake = (texture(t_detail, w * 0.31).b - 0.5) * 0.010;            // a hand, not a machine
	off += shake;
	ink = max(ink, stroke(off, 0.018, px));                                  // the shore
	if (off < 0.0) {
		for (int i = 1; i < 5; i++) {                                         // the water lines along it, thinning out
			float at = 0.045 * float(i) + 0.012 * float(i * i);
			ink = max(ink, stroke(off + at, 0.0060, px) * (0.95 - 0.15 * float(i)));
		}
		// rays of the wind rose over open water
		vec2 q = w - rose_at.xy;
		float r = length(q);
		float a = atan(q.x, q.y) / 6.2831853 * 32.0;
		float ray = abs(fract(a + 0.5) - 0.5) / 32.0 * 6.2831853 * r;
		float near = smoothstep(rose_at.z * 1.02, rose_at.z * 1.05, r);
		ink = max(ink, stroke(ray, 0.0040, px) * 0.55 * near);
	} else {
		float lv = (s.x - sea) / 0.052;                                        // contour lines, every fifth stronger
		float n = floor(lv + 0.5);
		float d = (lv - n) * 0.052 / g + shake * 0.6;
		if (n > 0.5) { ink = max(ink, stroke(d, mod(n, 5.0) < 0.5 ? 0.010 : 0.0050, px) * 0.80); }
		// hachures down the steep sides
		float a = atan(s.y, s.z) * 26.0;
		float len = fract(lv * 1.0);
		float steep = smoothstep(0.13, 0.32, g) * smoothstep(0.05, 0.12, s.x - sea);
		float h = abs(fract(a / 6.2831853 * 6.0) - 0.5) * 2.0;
		ink = max(ink, smoothstep(0.62, 0.95, h) * steep * smoothstep(0.95, 0.55, len) * 0.75 * smoothstep(0.0075, 0.0035, px));
	}
	// the rose itself
	vec2 q = (w - rose_at.xy) / rose_at.z;
	if (dot(q, q) < 1.0) {
		vec2 p = texture(t_rose, q * 0.4852 + 0.5).rg;
		ink = max(ink * 0.35, p.r);
		red = p.g;
	}
	// the grid of the chart
	vec2 c = abs(fract(w / 1.6 + 0.5) - 0.5) * 1.6;
	ink = max(ink, max(stroke(c.x, 0.003, px), stroke(c.y, 0.003, px)) * 0.30);
	return vec2(ink, red);
}

// The paper with its washes of colour. wash: how much of them is on yet.
vec3 tinted(vec2 w, vec3 s, float wash, float dry) {
	vec3 paper = paper_col * texture(t_paper, w * 0.23).rgb;
	float blot = texture(t_detail, w * 0.047).b * 0.6 + texture(t_detail, w.yx * 0.021 + 0.3).b * 0.4;
	paper *= mix(vec3(1.0), vec3(0.86, 0.76, 0.62), smoothstep(0.45, 0.75, blot) * 0.8);          // foxed and brown with age
	float g = max(length(s.yz), 0.02);
	float off = (s.x - sea) / g;
	float pool = 0.80 + 0.40 * texture(t_detail, w * 0.13 + 0.7).b;                                    // where the brush lay longer
	vec3 t = vec3(1.0);
	if (off < 0.0) {
		t = mix(sea_col * 1.18, sea_col * 0.80, exp(off * 5.0));
	} else {
		float h = (s.x - sea) / (1.0 - sea);
		t = mix(low_col, high_col, smoothstep(0.10, 0.36, h + (blot - 0.5) * 0.2));
		t = mix(t, peak_col, smoothstep(0.42, 0.60, h));
		t = mix(t, low_col * 0.72, exp(-off * 9.0) * 0.55);                                                 // a darker edge along the shore
	}
	return mix(paper, paper * mix(vec3(1.0), t * 1.22, clamp(pool, 0.0, 1.0)), wash * dry);
}
