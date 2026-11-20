shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D ridges : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D valley : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wide_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ortho : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cover : filter_linear_mipmap, repeat_disable;
uniform sampler2D ground_ao : filter_linear_mipmap, repeat_disable;
uniform sampler2D forest : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rice : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 land;
varying vec2 wide_uv;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	land = p.xz;
	// Projection and view calibration supplied with the overhead photograph.
	float w = 3875.6709 - .9999755*p.y - .00699994*p.z;
	wide_uv = .5 + .5*vec2(1.2342936*(p.x+65.), -2.1942997*(.00699994*p.y-.9999755*p.z-20.46019))/w;
}

void fragment() {
	vec2 uv = (land + vec2(2160., 1760.)) / vec2(4320., 3520.);
	float edge = smoothstep(0., 160., min(2160.-abs(land.x), 1760.-abs(land.y)));
	vec3 base = mix(texture(ridges, land / 14700. + 0.5).rgb, texture(valley, uv).rgb, edge);
	vec4 mask = texture(cover, uv) * edge;
	float courtyard = smoothstep(0.40, 0.995, mask.a);
	vec2 survey_uv = (land + vec2(1320., 870.)) / vec2(2100., 1675.);
	vec2 margin = min(survey_uv, 1. - survey_uv) * vec2(2100., 1675.);
	vec4 aerial = texture(ortho, survey_uv);
	float d = distance(CAMERA_POSITION_WORLD.xz, land);
	float far_mix = smoothstep(25., 245., d);
	vec2 rows = mat2(vec2(.956,.293),vec2(-.293,.956)) * land;
	vec3 woodland = texture(forest, land / 67.).rgb;
	vec3 paddy = texture(rice, rows / vec2(9.4, 15.5)).rgb;
	vec3 grass = texture(meadow, land / 5.7).rgb;
	vec3 earth = texture(soil, land / 2.8).rgb;
	vec3 stone = texture(paving, land / 3.3).rgb;
	vec3 close = mix(earth, grass, .55);
	close = mix(close, mix(earth, woodland, .70), mask.r);
	close = mix(close, paddy, mask.g);
	close = mix(close, grass, mask.b);
	close = mix(close, stone, courtyard);
	base = mix(base, woodland, mask.r * .47);
	vec2 wide_margin = min(wide_uv,1.-wide_uv);
	float wide_weight = smoothstep(0.,.055,min(wide_margin.x,wide_margin.y))*(.07+.60*far_mix);
	base = mix(base,texture(wide_map,wide_uv).rgb*vec3(.90,.94,.88),wide_weight);
	base = mix(base, aerial.rgb, aerial.a * smoothstep(0., 64., min(margin.x,margin.y)) * (.19 + .67*far_mix));
	base = mix(base, close, (1.-far_mix)*edge*.88);
	vec3 ao = texture(ground_ao, uv).rgb * edge;
	// The blue survey channel follows buildings. Replace the roofs visible in the
	// aerial photograph with the lane paving beneath the actual 3D houses.
	float block = textureLod(ground_ao,uv,3.2).b * edge;
	float built = max(smoothstep(.015,.28,block),smoothstep(.035,.54,courtyard));
	vec3 verge = mix(grass,earth,.46+ .29*courtyard);
	// Break up repeating slabs between houses with a second, rotated paving scale.
	vec2 cross_lane = mat2(vec2(.80,.60),vec2(-.60,.80)) * land;
	vec3 worn_stone = mix(stone,texture(paving,cross_lane/5.9).rgb,.46);
	vec3 lane = mix(verge,worn_stone,.18+.72*courtyard);
	base = mix(base,lane,built*.97);
	base = mix(base, paddy, mask.g * far_mix * .15);
	ALBEDO = base * vec3(.86,.90,.89) * (1. - ao.r*.57) * (1. - ao.g*.35);
	ROUGHNESS = .95;
}
