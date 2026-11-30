shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// AAA Longquan Celadon Glaze & Polished Resin Miniature Sand-Table Water Shader (龙泉梅子青·粉青釉微缩水体):
// Parallactic submerged carved-boxwood depth + subtle Song-celadon ice-crackle network + glossy resin Fresnel glint
uniform vec4 turbid_color : source_color = vec4(0.24, 0.30, 0.18, 1.0);
uniform vec4 clear_color : source_color = vec4(0.06, 0.38, 0.37, 1.0);
uniform vec4 shallow_celadon : source_color = vec4(0.24, 0.64, 0.60, 1.0);
uniform vec4 jade_glint : source_color = vec4(0.70, 0.92, 0.88, 1.0);
uniform float clarity_ratio : hint_range(0.0, 1.0) = 0.35;

varying vec3 local_pos;
varying vec3 world_pos;
varying vec3 world_eye_dir;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 a = fract(p.xyx * vec3(127.1, 311.7, 74.7));
	a += dot(a, a + 34.5);
	return fract(vec2(a.x * a.y, a.y * a.z));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// Delicate Longquan / Ge-kiln celadon glaze ice-crackle network (冰裂纹)
float celadon_crackle(vec2 p) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 off = vec2(float(i), float(j));
			vec2 rnd = hash22(ip + off);
			vec2 diff = off + 0.16 + 0.68 * rnd - fp;
			float d = dot(diff, diff);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	return 1.0 - smoothstep(0.008, 0.052, edge);
}

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_eye_dir = normalize(world_pos - INV_VIEW_MATRIX[3].xyz);
}

void fragment() {
	vec2 xz = local_pos.xz;
	float t = TIME;

	// Optical parallax into the submerged carved-boxwood basin
	vec2 view_horiz = world_eye_dir.xz / max(abs(world_eye_dir.y), 0.38);
	vec2 sub_xz = xz + view_horiz * 0.022;

	// Distinguish broader East Longwu Reservoir basin from meandering West/Central Qingshan Creek
	float reservoir_mask = smoothstep(-0.05, 0.48, sub_xz.x) * (1.0 - smoothstep(0.55, 0.96, length(sub_xz - vec2(0.46, -0.18))));
	float depth_est = clamp(0.38 + 0.52 * reservoir_mask + 0.18 * sin(sub_xz.x * 7.0 - sub_xz.y * 5.0), 0.15, 1.0);

	// Submerged carved-wood contour rings & golden resin caustics visible through clear glaze
	float submerged_rings = 0.5 + 0.5 * sin(length(sub_xz - vec2(0.42, -0.16)) * 56.0 + vnoise(sub_xz * 9.0) * 2.4);
	vec3 carved_bed_wood = mix(vec3(0.36, 0.25, 0.14), vec3(0.54, 0.39, 0.23), smoothstep(0.35, 0.75, submerged_rings));

	// Concentric reservoir ripples + gentle creek flow wavelets
	float r_res = length(xz - vec2(0.42, -0.16));
	float res_ripple = sin(r_res * 34.0 - t * 1.25);
	float creek_flow = sin(xz.x * 26.0 - xz.y * 18.0 + t * 1.45) * 0.6 + cos(xz.x * 42.0 + xz.y * 31.0 - t * 1.05) * 0.4;
	float wave = mix(creek_flow, res_ripple * 0.65 + creek_flow * 0.35, reservoir_mask);

	// Subtle caustic shimmer & Longquan celadon ice-crackle veins
	float c1 = vnoise(sub_xz * 18.0 + vec2(t * 0.22, -t * 0.16));
	float c2 = vnoise(sub_xz * 29.0 + vec2(-t * 0.28, t * 0.20));
	float caustics = smoothstep(0.58, 0.90, 1.0 - abs(c1 - c2) * 2.4);
	float crackle = celadon_crackle(sub_xz * 16.5);

	// Rich Longquan Plum-Celadon (梅子青) to Sky-Celadon (粉青) glaze color evolution
	vec3 clear_glaze = mix(shallow_celadon.rgb, clear_color.rgb, smoothstep(0.22, 0.88, depth_est));
	clear_glaze = mix(carved_bed_wood, clear_glaze, mix(0.84, 0.68, 1.0 - depth_est));
	clear_glaze += vec3(0.42, 0.74, 0.66) * caustics * 0.20 * clarity_ratio;
	clear_glaze = mix(clear_glaze, jade_glint.rgb * 0.92, crackle * 0.14 * clarity_ratio);

	vec3 turbid_algae = mix(turbid_color.rgb, vec3(0.32, 0.36, 0.21), 0.5 + 0.5 * wave);
	vec3 base = mix(turbid_algae, clear_glaze, clarity_ratio);

	// Glossy resin / celadon glaze Fresnel reflection & specular micro-normals
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	float spec_hint = (0.5 + 0.5 * wave) * (0.06 + 0.18 * clarity_ratio) + fresnel * (0.14 + 0.34 * clarity_ratio);
	ALBEDO = mix(base, jade_glint.rgb, clamp(spec_hint, 0.0, 0.72));

	float nx = cos(xz.x * 26.0 - xz.y * 18.0 + t * 1.45) * 0.045;
	float ny = sin(xz.x * 42.0 + xz.y * 31.0 - t * 1.05) * 0.045;
	NORMAL_MAP = normalize(vec3(0.5 + nx, 0.5 + ny, 1.0));
	NORMAL_MAP_DEPTH = mix(0.35, 0.65, clarity_ratio);

	ROUGHNESS = mix(0.30, 0.042, clarity_ratio);
	SPECULAR = mix(0.55, 0.96, clarity_ratio);
	METALLIC = mix(0.04, 0.08, clarity_ratio);
	EMISSION = mix(turbid_color.rgb * 0.04, shallow_celadon.rgb * (0.10 + 0.08 * caustics + 0.05 * crackle), clarity_ratio);
	ALPHA = mix(0.95, 0.88, clarity_ratio);
}
