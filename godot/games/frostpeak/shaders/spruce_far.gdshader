shader_type spatial;
// A snowy spruce as a photograph that turns with the viewer: eight sides at two heights in one sheet, four trees
// (tools/blender/frostpeak_trees.py), lit through its picture of surface directions, so the sun side is bright and the far
// side falls into shade. In the shadow map it turns to the sun instead. One quad a tree, for all but the nearest.
render_mode cull_disabled, specular_disabled;

uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nrm : filter_linear_mipmap, repeat_disable;
uniform float near_cut = 0.0;  // nearer than this the full tree stands instead (0: never)
uniform vec4 heights = vec4(11.0, 12.5, 9.0, 12.0);
uniform vec3 tint : source_color = vec3(1.0);

varying flat vec2 cell;
varying flat vec3 bx;
varying flat vec3 by;
varying flat vec3 bz;
varying flat float seen;
varying flat float shade;
varying flat float size;

float h1(vec2 p) {
	p = fract(p * vec2(0.3183099, 0.3678794) + 0.1) * 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float k = length(MODEL_MATRIX[1].xyz);
	float r = h1(floor(o.xz * 3.0));
	int kind = int(INSTANCE_CUSTOM.x * 3.99);
	float h = heights[kind] * k;
	vec3 mid = o + vec3(0.0, h * 0.5, 0.0);
	vec3 to = IN_SHADOW_PASS ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - mid;
	float dist = length(to);
	to /= dist;
	float az = atan(to.x, to.z) - atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	float el = asin(clamp(to.y, -1.0, 1.0));
	float row = step(0.42 + (r - 0.5) * 0.12, el);
	cell = vec2(mod(round(az / TAU * 8.0) + 16.0, 8.0), float(kind) * 2.0 + row);
	float e = row > 0.5 ? 0.733 : 0.105;
	vec2 flat_to = normalize(to.xz + vec2(1e-5));
	bz = vec3(flat_to.x * cos(e), sin(e), flat_to.y * cos(e));
	bx = normalize(vec3(flat_to.y, 0.0, -flat_to.x));
	by = cross(bz, bx);
	size = h * 1.04;
	vec3 w = mid + bx * VERTEX.x * size * 0.5 * length(MODEL_MATRIX[0].xyz) / k + by * VERTEX.y * size;
	seen = near_cut > 0.0 && !IN_SHADOW_PASS ? smoothstep(near_cut - 0.7, near_cut + 0.7, distance(INV_VIEW_MATRIX[3].xyz, o + vec3(0.0, k * 5.5, 0.0))) : 1.0;
	if (seen <= 0.0) {
		w = o;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	shade = 0.82 + 0.36 * fract(r * 7.3);
}

void fragment() {
	vec2 uv = (cell + clamp(UV, vec2(0.004), vec2(0.996))) / vec2(8.0, 8.0);
	vec4 c = texture(t_col, uv);
	if (IN_SHADOW_PASS) {
		c.a = textureLod(t_col, uv, 2.5).a;      // fine twigs would only speckle the snow
	}
	// far off the picture's fine twigs average out: ask for less of them, or crowns grow thin
	vec2 px = fwidth(uv * vec2(textureSize(t_col, 0)));
	float lod = clamp(log2(max(px.x, px.y)) * 0.25, 0.0, 1.0);
	float cut = mix(0.42, 0.16, lod);
	float a = c.a;
	if (seen < 1.0 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) < 1.0 - seen) {    // the pixels the full tree leaves (an alpha of 0 here would be smoothed to a half)
		discard;
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = cut + 0.1;
	ALPHA_TEXTURE_COORDINATE = uv * vec2(textureSize(t_col, 0));
	vec4 m = texture(t_nrm, uv);
	vec2 d = m.rg * 2.0 - 1.0;
	float dz = sqrt(max(0.05, 1.0 - dot(d, d)));
	NORMAL = normalize((VIEW_MATRIX * vec4(bx * d.x + by * d.y + bz * dz, 0.0)).xyz);
	float ao = mix(0.35, 1.0, m.b);
	float white = smoothstep(0.08, 0.32, c.g);
	ALBEDO = mix(c.rgb * vec3(0.52, 0.64, 0.6), c.rgb * vec3(0.84, 0.92, 1.0), white) * tint * mix(shade, 1.0, white) * mix(0.7, 1.0, ao) * mix(1.0, 0.85, lod);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.9;
	// the crown is round, not a board: its middle stands towards the viewer when shadows are looked up
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(bz, 0.0)).xyz * dz * size * 0.12;
	BACKLIGHT = c.rgb * 0.1;
}
