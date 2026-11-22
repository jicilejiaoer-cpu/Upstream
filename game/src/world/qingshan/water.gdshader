shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep_color : source_color = vec4(.19,.39,.355,1.);
uniform vec4 sky_color : source_color = vec4(.54,.69,.68,1.);
uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
uniform bool reflect_shore = false;
uniform float grazing_reflection : hint_range(0.0, 1.0) = 0.0;
uniform vec4 reflection_light : source_color = vec4(1.);
uniform float pollution : hint_range(0.0, 1.0) = 0.0;
uniform float brightness_boost : hint_range(0.0, 0.35) = 0.0;
varying vec2 shoreline;

// Four compass faces captured from the reservoir. This keeps the water local to
// Longwu without a second scene render for every ripple on the Web renderer.
vec3 reflected_bank(vec3 ray, float lod) {
	vec2 uv;
	float face;
	if (abs(ray.z) >= abs(ray.x)) {
		face = ray.z < 0. ? 0. : 2.;
		uv = vec2(ray.z < 0. ? ray.x : -ray.x, -ray.y) / max(.001,abs(ray.z));
	} else {
		face = ray.x > 0. ? 1. : 3.;
		uv = vec2(ray.x > 0. ? ray.z : -ray.z, -ray.y) / max(.001,abs(ray.x));
	}
	float inset = exp2(lod) / float(textureSize(shore,0).y);
	uv = clamp(uv*.5+.5,vec2(inset),vec2(1.-inset));
	return textureLod(shore,vec2((uv.x+face)*.25,uv.y),lod).rgb;
}

void vertex() {
	shoreline = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	vec2 a = texture(ripples, shoreline*vec2(.055,.082) + TIME*vec2(.005,.002)).rg*2.-1.;
	vec2 b = texture(ripples, shoreline.yx*vec2(.103,.074) - TIME*vec2(.003,.005)).rg*2.-1.;
	float distance_fade = smoothstep(12.,160.,length(VERTEX));
	vec2 wave = (a*.64 + b*.36) * mix(.052,.018,distance_fade);
	vec3 to_eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 wave_normal = normalize(vec3(wave.x,1.,wave.y));
	float fresnel = pow(1.-clamp(dot(wave_normal,to_eye),0.,1.), 3.);

	// Blend clean jade water toward turbid algae yellow-green according to pollution k.
	vec3 clean_deep = deep_color.rgb;
	vec3 clean_sky = sky_color.rgb;
	vec3 turbid_deep = vec3(.28, .35, .13);
	vec3 turbid_sky = vec3(.48, .54, .30);
	vec3 cur_deep = mix(clean_deep, turbid_deep, pollution);
	vec3 cur_sky = mix(clean_sky, turbid_sky, pollution);
	vec3 water = mix(cur_deep, cur_sky, .06 + .18*fresnel);

	// Subtle drifting algae scum patches at higher pollution levels.
	float scum = smoothstep(0.25, 0.85, (a.x + b.y) * 0.5 + 0.5) * smoothstep(0.35, 1.0, pollution);
	water = mix(water, vec3(.46, .55, .18), scum * 0.42);
	water *= (1.0 + brightness_boost);

	ALBEDO = water;
	SPECULAR = mix(.14, .03, pollution);
	if (reflect_shore || grazing_reflection > 0.0) {
		vec3 reflected = reflect(-to_eye, wave_normal);
		// Low detail keeps the sky reflection without sampling the four shore faces.
		vec3 bank = mix(vec3(.58,.70,.75), vec3(.21,.39,.62), clamp(reflected.y, 0., 1.));
		if (reflect_shore) {
			bank = reflected_bank(reflected, mix(1.25,2.75,distance_fade));
		}
		float refl_scale = clamp(1.0 - pollution * 0.85, 0.12, 1.0);
		float reflection = (.24 + .53*fresnel) * refl_scale;
		reflection = mix(reflection, .54 + .42*fresnel, grazing_reflection);
		ALBEDO *= 1. - reflection;
		EMISSION = bank * reflection_light.rgb * reflection * vec3(.79,.92,.90);
		SPECULAR = mix(.18, .04, pollution);
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*wave_normal);
	ROUGHNESS = mix(mix(.36,.52,distance_fade), .78, pollution);
}
