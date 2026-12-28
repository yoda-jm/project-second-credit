shader_type spatial;
// Spectators as photographs that turn with the viewer: twelve people, four poses, eight sides (tools/blender/
// frostpeak_crowd.py). The coat takes the instance colour, the hat and scarf the custom one; each claps, cheers and
// bounces in its own time. custom.a holds the person (whole twelfths) and a chance (the rest).
render_mode cull_disabled, specular_disabled;

uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nrm : filter_linear_mipmap, repeat_disable;
uniform float near_cut = 13.0;
uniform float hop = 1.0;        // how lively they are

varying flat vec2 cell;
varying flat vec3 bx;
varying flat vec3 by;
varying flat vec3 bz;
varying flat float seen;
varying flat vec3 coat;
varying flat vec3 hat;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = length(MODEL_MATRIX[1].xyz);
	float who = floor(INSTANCE_CUSTOM.a * 12.0);
	float luck = fract(INSTANCE_CUSTOM.a * 12.0);
	float t = TIME * (0.85 + luck * 0.4) + luck * 57.0;
	// a few seconds of each: watching, clapping, arms up
	float mood = fract(sin(floor(t / 3.7) * 12.9 + luck * 78.2) * 43758.5);
	float pose = mood < 0.5 - 0.15 * hop ? 0.0 : (mood < 0.86 ? 1.0 + step(0.5, fract(t * 2.6)) : 3.0);
	pose = hop < 0.5 && pose > 2.5 ? 0.0 : pose;
	o.y += (pose > 2.5 ? 0.09 : 0.012) * hop * abs(sin(t * 7.0)) * k;
	vec3 mid = o + vec3(0.0, 1.04 * k, 0.0);
	vec3 to = IN_SHADOW_PASS ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - mid;
	float dist = length(to);
	to /= dist;
	float az = atan(to.x, to.z) - atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	cell = vec2(mod(round(az / TAU * 8.0) + 16.0, 8.0) + pose * 8.0, who);
	float e = clamp(asin(clamp(to.y, -1.0, 1.0)), -0.1, 0.45);
	vec2 h = normalize(to.xz + vec2(1e-5));
	bz = vec3(h.x * cos(e), sin(e), h.y * cos(e));
	bx = normalize(vec3(h.y, 0.0, -h.x));
	by = cross(bz, bx);
	seen = near_cut > 0.0 && !IN_SHADOW_PASS ? smoothstep(near_cut - 0.01, near_cut + 0.01, dist) : 1.0;
	vec3 w = mid + (bx * VERTEX.x * 1.2 + by * VERTEX.y * 2.2) * k;
	if (seen <= 0.0) {
		w = o;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	coat = COLOR.rgb;
	hat = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec2 uv = (cell + clamp(UV, vec2(0.012, 0.007), vec2(0.988, 0.993))) / vec2(32.0, 12.0);
	vec4 c = texture(t_col, uv);
	float a = c.a;
	if (seen < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > seen) {
		a = 0.0;
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.5;
	ALPHA_TEXTURE_COORDINATE = uv * vec2(textureSize(t_col, 0));
	vec3 m = texture(t_nrm, uv).rgb;
	vec2 d = m.rg * 2.0 - 1.0;
	float dz = sqrt(max(0.05, 1.0 - dot(d, d)));
	NORMAL = normalize((VIEW_MATRIX * vec4(bx * d.x + by * d.y + bz * dz, 0.0)).xyz);
	vec3 dye = mix(mix(vec3(1.0), hat * 1.2, smoothstep(0.08, 0.17, m.b) * step(fract(uv.y * 12.0), 0.42)), coat * 1.2, smoothstep(0.55, 0.85, m.b));
	ALBEDO = c.rgb * dye;
	ROUGHNESS = 0.9;
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(bz, 0.0)).xyz * dz * 0.18;
}
