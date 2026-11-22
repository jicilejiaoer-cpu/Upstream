shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://src/world/qingshan/shore_reflection.gdshaderinc"

uniform sampler2D sky_photo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shore_photo : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 point;
varying vec3 face_normal;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	face_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float pane = COLOR.r;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - point);
	vec3 normal = normalize(face_normal + vec3(.018*(pane-.45),.012*sin(pane*25.),0.));
	vec3 ray = reflect(-eye,normal);
	vec2 uv = vec2(atan(ray.x, ray.z) / TAU + .5, acos(clamp(ray.y,-1.,1.)) / PI);
	vec3 sky = textureLod(sky_photo,uv,2.).rgb;
	vec3 reflected = mix(shore_radiance(shore_photo,ray,2.),sky,smoothstep(.025,.17,ray.y));
	float incidence = 1.-abs(dot(eye,normal));
	float reflectance = .46+.14*pane+.23*incidence*incidence;
	vec3 glazing = mix(vec3(.062,.14,.18),vec3(.19,.29,.33),pane);
	ALBEDO = glazing*(.93-.30*reflectance);
	EMISSION = reflected*vec3(.65,.83,1.)*reflectance;
	METALLIC = .18;
	ROUGHNESS = .21 + .07*pane;
	SPECULAR = .42;
}
