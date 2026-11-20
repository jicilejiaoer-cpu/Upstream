shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep_color : source_color = vec4(.19,.39,.355,1.);
uniform vec4 sky_color : source_color = vec4(.54,.69,.68,1.);
uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
uniform bool reflect_shore = false;
uniform vec4 reflection_light : source_color = vec4(1.);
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
	vec3 water = mix(deep_color.rgb, sky_color.rgb, .06 + .18*fresnel);
	ALBEDO = water;
	SPECULAR = .08;
	if (reflect_shore) {
		vec3 reflected = reflect(-to_eye, wave_normal);
		vec3 bank = reflected_bank(reflected, mix(1.25,2.75,distance_fade));
		float reflection = .24+.53*fresnel;
		ALBEDO *= 1.-reflection;
		// The four shoreline views already include daylight. Keep their reflection
		// out of the diffuse term so the sun does not light the image twice.
		EMISSION = bank * reflection_light.rgb * reflection * vec3(.79,.92,.90);
		SPECULAR = .18;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*wave_normal);
	ROUGHNESS = mix(.43,.54,distance_fade);
}
