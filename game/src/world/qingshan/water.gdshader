shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep_color : source_color = vec4(.075,.235,.205,1.);
uniform vec4 sky_color : source_color = vec4(.36,.48,.47,1.);
uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
uniform bool reflect_shore = false;
varying vec2 shoreline;

// Four compass faces captured from the reservoir. This keeps the water local to
// Longwu without a second scene render for every ripple on the Web renderer.
vec3 reflected_bank(vec3 ray) {
	vec2 uv;
	float face;
	if (abs(ray.z) >= abs(ray.x)) {
		face = ray.z < 0. ? 0. : 2.;
		uv = vec2(ray.z < 0. ? ray.x : -ray.x, -ray.y) / max(.001,abs(ray.z));
	} else {
		face = ray.x > 0. ? 1. : 3.;
		uv = vec2(ray.x > 0. ? ray.z : -ray.z, -ray.y) / max(.001,abs(ray.x));
	}
	uv = clamp(uv*.5+.5,vec2(.002),vec2(.998));
	return texture(shore,vec2((uv.x+face)*.25,uv.y)).rgb;
}

void vertex() {
	shoreline = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
}
void fragment() {
	vec2 a = texture(ripples, shoreline*.080 + TIME*vec2(.009,.004)).rg*2.-1.;
	vec2 b = texture(ripples, shoreline*.139 - TIME*vec2(.006,.010)).rg*2.-1.;
	vec2 ripple = (a + b)*.18;
	float fresnel = pow(1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.), 3.);
	ALBEDO = mix(deep_color.rgb, sky_color.rgb, .06 + .36*fresnel) * (.98 + ripple.x*.13);
	if (reflect_shore) {
		vec3 to_eye = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
		vec3 reflected = reflect(-to_eye, normalize(vec3(ripple.x*.34,1.,ripple.y*.34)));
		vec3 bank = reflected_bank(reflected);
		bank = mix(vec3(dot(bank,vec3(.24,.65,.11))),bank,.73);
		ALBEDO = mix(deep_color.rgb,bank*vec3(.65,.74,.73),.20+.52*fresnel);
	}
	NORMAL_MAP = vec3(ripple*.5+.5, 1.);
	NORMAL_MAP_DEPTH = .7;
	ROUGHNESS = .53;
	SPECULAR = .12;
}
