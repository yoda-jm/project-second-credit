shader_type spatial;
// The sea in the tray: clear over the shallows, where the sand shows through, bottle green further out; small ripples under
// a slow swell, and lace of foam where it meets the island. Opaque, so that it can mirror the coast. Ours (CC BY-SA 4.0).
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_col : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 map_size = vec2(40.0, 28.0);
uniform vec3 deep : source_color = vec3(0.035, 0.125, 0.145);
uniform vec3 clear : source_color = vec3(0.15, 0.34, 0.32);
uniform vec3 window_dir = vec3(0.18, 0.8, -0.57);       // where the studio's big window hangs, seen from the table
uniform float window_light = 0.42;
varying vec3 w;

vec4 at(vec2 p) { return textureLod(field, (p + 0.5) / map_size, 0.0); }

float swell(vec2 p) {
	float t = TIME;
	return 0.03 * sin(dot(p, vec2(0.8, 0.6)) * 1.3 + t * 0.9) + 0.02 * sin(dot(p, vec2(-0.4, 0.9)) * 2.3 + t * 1.3) + 0.012 * sin(dot(p, vec2(0.95, -0.3)) * 4.1 + t * 1.9);
}

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w.xz;
	float calm = 1.0 - smoothstep(0.02, 0.2, at(p).r);
	float e = 0.1;
	float h = swell(p);
	VERTEX.y += h * calm;
	NORMAL = normalize(vec3((swell(p - vec2(e, 0.0)) - swell(p + vec2(e, 0.0))) * calm, 2.0 * e, (swell(p - vec2(0.0, e)) - swell(p + vec2(0.0, e))) * calm));
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	float t = TIME;
	vec2 p = w.xz;
	vec4 f = at(p);
	float g = f.r;
	vec2 past = max(max(-0.5 - p, p + 0.5 - map_size), 0.0);
	f.b *= 1.0 - smoothstep(0.0, 1.5, length(past));                    // the shallows end past the map's edge too
	float gust = texture(cloud, p * 0.03 + t * 0.004).r;               // breeze on some of it, slick elsewhere
	vec2 a = texture(waves, p * 0.19 + vec2(t * 0.012, t * 0.009)).xy * 2.0 - 1.0;
	vec2 b = texture(waves, p.yx * 0.43 + vec2(-t * 0.02, t * 0.016)).xy * 2.0 - 1.0;
	vec2 c = texture(waves, p * 1.1 + vec2(t * 0.03, -t * 0.024)).xy * 2.0 - 1.0;
	vec2 n = a * 0.8 + b * 0.6 + c * 0.35 * smoothstep(0.35, 0.65, gust);
	n *= 0.4 + 0.75 * gust;
	float far = clamp(length(VERTEX) / 14.0, 0.0, 1.0);
	n += (texture(waves, p.yx * 2.7 + vec2(-t * 0.05, t * 0.04)).xy * 2.0 - 1.0) * 0.3 * (1.0 - far);   // close to, a finer ripple breaks the mirror
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.75;
	// depth: from the sand's edge out
	float shore = smoothstep(0.0, 0.125, g);
	float shelf = smoothstep(0.02, 0.5, f.b + (texture(cloud, p * 0.09).r - 0.5) * 0.16);
	vec3 col = mix(deep * (0.75 + 0.5 * gust), clear, shelf * 0.75);
	float foam = 0.0;
	float torn = textureLod(cloud, p * 0.8 + n * 0.12 + t * 0.012, 2.0).r;
	if (g > 0.015 || shelf > 0.02) {          // only near the land: the sand, and the foam
		vec3 bed = textureLod(sand_col, p * 0.23 + n * 0.02, 2.0).rgb * vec3(1.1, 1.0, 0.85);
		col = mix(col, bed * mix(clear * 1.9, vec3(0.5), shore), smoothstep(0.35, 1.0, shelf * 0.55 + shore * 0.75) * 0.8);
		// foam: a line that breathes at the sand, a second thinner one behind it, torn by the ripples
		float rip = torn * 0.6 + textureLod(cloud, p * 2.3 - t * 0.02, 1.0).r * 0.4;
		float slow = textureLod(cloud, p * 0.075 + 0.15, 0.0).r;
		float breath = 0.012 * sin(t * 0.8 + slow * 14.0);
		float edge = smoothstep(0.075, 0.12, g + breath);
		float second = smoothstep(0.018, 0.0, abs(g - 0.052 + breath * 1.6));
		foam = clamp(edge * smoothstep(0.36, 0.72, rip + edge * 0.12) * 0.8 + second * smoothstep(0.46, 0.7, rip) * 0.5, 0.0, 1.0);
		float bare = smoothstep(0.44, 0.6, slow * 0.6 + textureLod(cloud, p * 0.27, 0.0).r * 0.4);        // the sea breaks on some of the shore, laps at the rest
		foam *= bare * smoothstep(0.3, 0.55, torn) + 0.06;
	}
	ALBEDO = mix(col, vec3(0.66, 0.7, 0.69), foam);
	ROUGHNESS = mix(mix(0.16, 0.08, far), 0.7, foam);
	SPECULAR = mix(0.5, 0.3, foam);
	vec2 fine_ = (texture(waves, p * 2.3 + vec2(t * 0.04, -t * 0.05)).xy * 2.0 - 1.0) * 0.5;
	// the window: four tall panes mirrored by the ripples (the room's own picture is too dim overhead to be seen from here)
	vec3 up = normalize(vec3(-(n.x + fine_.x) * 0.15, 1.0, -(n.y + fine_.y) * 0.15));
	vec3 eye = normalize(w - CAMERA_POSITION_WORLD);
	vec3 r = reflect(eye, up);
	vec3 f_ = normalize(window_dir);
	vec3 u_ = normalize(cross(vec3(0.0, 0.0, -1.0), f_));
	vec3 v_ = cross(f_, u_);
	vec2 q = vec2(dot(r, u_), dot(r, v_)) / max(dot(r, f_), 0.05);
	float mull = smoothstep(0.0, 0.05, abs(abs(q.x) - 0.14)) * smoothstep(0.0, 0.05, abs(q.x)) * smoothstep(0.0, 0.04, abs(q.y));      // its bars, blurred by the water
	float pane = smoothstep(0.42, 0.05, abs(q.x)) * smoothstep(0.26, 0.02, abs(q.y));
	pane = pane * pane * mix(0.55, 1.0, mull) * 1.5;
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(-eye, up), 0.0, 1.0), 5.0);
	EMISSION = vec3(0.86, 0.94, 1.0) * pane * window_light * (0.12 + fres) * (1.0 - foam);
}
