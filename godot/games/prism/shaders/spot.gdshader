shader_type spatial;
// Prism Breaker: what a piece of glass does to the sunlight on the stone. The piece itself is drawn again, flattened along the
// sun's rays onto the stone (view3d/prism_chips.gd), so the outline is its own; the light it lets by depends on how much
// glass it crossed and on how the faces turn it. CC BY-SA 4.0.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://games/prism/shaders/bench.gdshaderinc"
uniform vec4 planes[7];
uniform int plane_n = 7;
uniform vec4 balls[4];
uniform int ball_n = 4;
varying vec3 wpos;
varying vec3 lpos;
varying flat vec4 tint;
varying flat vec3 ray;                // the way the light goes, seen from the piece
varying flat float size;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
	tint = INSTANCE_CUSTOM;
	vec3 a = vec3(MODEL_MATRIX[0].x, MODEL_MATRIX[1].x, MODEL_MATRIX[2].x);
	vec3 b = vec3(MODEL_MATRIX[0].z, MODEL_MATRIX[1].z, MODEL_MATRIX[2].z);
	ray = normalize(cross(a, b));         // the one direction that the flattening makes nothing of
	size = length(a - ray * dot(a, ray));
}

// How far to the skin from p along d, and which way that skin looks.
float skin(vec3 p, vec3 d, out vec3 n) {
	float t = 1e3;
	n = d;
	for (int i = 0; i < plane_n; i++) {
		float den = dot(planes[i].xyz, d);
		if (den > 1e-3) {
			float k = (planes[i].w - dot(planes[i].xyz, p)) / den;
			if (k < t) { t = k; n = planes[i].xyz; }
		}
	}
	for (int i = 0; i < ball_n; i++) {
		vec3 c = balls[i].xyz - p;
		float h = dot(c, d);
		float disc = h * h - dot(c, c) + balls[i].w * balls[i].w;
		if (h > 0.0 && disc > 0.0) {
			float k = h - sqrt(disc);
			if (k > -0.02 && k < t) { t = k; n = (c - d * k) / balls[i].w; }
		}
	}
	return max(t, 0.0);
}

void fragment() {
	vec3 n0;
	vec3 n1;
	float len = skin(lpos, ray, n0) + skin(lpos, -ray, n1);
	float low = clamp(dot(n0, ray), 0.0, 1.0);
	float high = clamp(dot(n1, -ray), 0.0, 1.0);
	float pass_by = low * high;                                   // faces that meet the light squarely let it by
	float lens = smoothstep(0.06, 0.0, abs(low - high)) * smoothstep(0.45, 0.8, pass_by);       // two that are parallel do not turn it
	float lane = texture(t_detail, lpos.xz * 0.45 + lpos.y * 0.3 + tint.a).b;
	float thread = exp(-pow((lane - 0.5) / 0.035, 2.0)) * smoothstep(0.1, 0.4, len) * 1.5;
	vec3 lit = sun_col * sun_dir.y * window(wpos) * through(wpos);
	vec3 c = stone(wpos.xz) * (sky_col * 0.7 + lit * pow(max(tint.rgb, vec3(0.01)), vec3(0.25 + len * (0.5 + size))) * (0.12 + 0.55 * pass_by + 0.35 * lens + thread));
	ALBEDO = OUT(c);
	ALPHA = smoothstep(0.0, 0.16, len) * 0.96;
}
