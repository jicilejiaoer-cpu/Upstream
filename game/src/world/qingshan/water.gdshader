shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://src/world/qingshan/shore_reflection.gdshaderinc"

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep_color : source_color = vec4(.19,.39,.355,1.);
uniform vec4 sky_color : source_color = vec4(.54,.69,.68,1.);
uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
uniform bool reflect_shore = false;
uniform sampler2D depth_field : filter_linear, repeat_disable;
uniform vec4 depth_rect = vec4(0.,0.,1.,1.);
uniform sampler2D planar_shore : source_color, filter_linear, repeat_disable;
uniform bool use_planar_shore = false;
uniform float grazing_reflection : hint_range(0.0, 1.0) = 0.0;
uniform vec4 reflection_light : source_color = vec4(1.);
uniform float pollution : hint_range(0.0, 1.0) = 0.0;
uniform float brightness_boost : hint_range(0.0, 0.35) = 0.0;
varying vec2 shoreline;

void vertex() {
	shoreline = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}

void fragment() {
	vec2 a = texture(ripples, shoreline*vec2(.055,.082) + TIME*vec2(.005,.002)).rg*2.-1.;
	vec2 b = texture(ripples, shoreline.yx*vec2(.103,.074) - TIME*vec2(.003,.005)).rg*2.-1.;
	float distance_fade = smoothstep(12.,160.,length(VERTEX));
	vec2 wave = (a*.64 + b*.36) * mix(.052,.018,distance_fade);
	vec2 capillary = texture(ripples, shoreline*vec2(.27,.31) + TIME*vec2(-.011,.009)).rg*2.-1.;
	wave += capillary*.017*(1.-distance_fade);
	vec3 to_eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 wave_normal = normalize(vec3(wave.x,1.,wave.y));
	float fresnel = pow(1.-clamp(dot(wave_normal,to_eye),0.,1.), 3.);

	// Blend clean jade water toward turbid algae yellow-green according to pollution k.
	vec3 clean_deep = deep_color.rgb;
	vec3 clean_sky = sky_color.rgb;
	vec3 turbid_deep = reflect_shore ? vec3(.20,.285,.215) : vec3(.28,.35,.13);
	vec3 turbid_sky = reflect_shore ? vec3(.365,.45,.38) : vec3(.48,.54,.30);
	vec3 cur_deep = mix(clean_deep, turbid_deep, pollution);
	vec3 cur_sky = mix(clean_sky, turbid_sky, pollution);
	vec3 water = mix(cur_deep, cur_sky, .06 + .18*fresnel);

	// Subtle drifting algae scum patches at higher pollution levels.
	float scum = smoothstep(0.25, 0.85, (a.x + b.y) * 0.5 + 0.5) * smoothstep(0.35, 1.0, pollution);
	vec3 suspended_algae = reflect_shore ? vec3(.32,.395,.23) : vec3(.46,.55,.18);
	water = mix(water, suspended_algae, scum*.42);
	// At the shallow viewing angle the sky dominates; looking down still reveals suspended algae.
	vec2 field_uv = (shoreline-depth_rect.xy)/depth_rect.zw;
	float in_field = step(0.,min(field_uv.x,field_uv.y))*step(max(field_uv.x,field_uv.y),1.);
	float shallow = reflect_shore ? in_field*(1.-smoothstep(.025,.80,texture(depth_field,field_uv).r)) : 0.;
	float wind = .5+.25*sin(dot(shoreline,vec2(.061,.035)) + TIME*.16)
	               +.25*sin(dot(shoreline,vec2(-.035,.052)) - TIME*.11);
	vec3 reservoir_body = mix(vec3(.065,.255,.37),vec3(.105,.255,.285),pollution);
	reservoir_body = mix(reservoir_body,vec3(.16,.36,.30),shallow*.82);
	water = mix(water, reservoir_body*(.89+.14*wind+.08*scum), grazing_reflection);
	water = mix(water,vec3(.29,.34,.20),shallow*(1.-grazing_reflection)*.21);
	water *= (1.0 + brightness_boost);

	ALBEDO = water;
	SPECULAR = mix(.14, .03, pollution);
	if (reflect_shore || grazing_reflection > 0.0) {
		vec3 reflected = reflect(-to_eye, wave_normal);
		// Low detail keeps the sky reflection without sampling the four shore faces.
		vec3 bank = mix(vec3(.58,.70,.75), vec3(.21,.39,.62), clamp(reflected.y, 0., 1.));
		if (reflect_shore) {
			bank = shore_radiance(shore,reflected, mix(1.25,2.75,distance_fade));
		}
		if (use_planar_shore) {
			vec2 mirror_uv = vec2(SCREEN_UV.x,1.-SCREEN_UV.y) + wave*vec2(.19,.31);
			vec4 local = texture(planar_shore, clamp(mirror_uv,vec2(.002),vec2(.998)));
			bank = mix(bank,local.rgb,local.a);
		}
		float refl_scale = clamp(1.0 - pollution * 0.85, 0.12, 1.0);
		float reflection = (.24 + .53*fresnel) * refl_scale;
		reflection = mix(reflection, .34 + .47*fresnel, grazing_reflection);
		ALBEDO *= 1. - reflection;
		vec3 scattered = mix(vec3(.035,.092,.13),vec3(.075,.14,.095),shallow) * grazing_reflection * (1.-.65*fresnel);
		EMISSION = bank * reflection_light.rgb * reflection * vec3(.86,.96,1.04) + scattered;
		SPECULAR = mix(.18, .04, pollution);
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*wave_normal);
	ROUGHNESS = mix(mix(.36,.52,distance_fade), .78, pollution);
	ROUGHNESS = mix(ROUGHNESS,.25+.13*pollution,grazing_reflection);
}
