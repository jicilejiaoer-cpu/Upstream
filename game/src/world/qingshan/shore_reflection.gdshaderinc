// Sample the four photographed compass faces with one filtered texel of padding.
vec3 shore_radiance(sampler2D strip, vec3 ray, float lod) {
	vec2 uv;
	float face;
	if (abs(ray.z) >= abs(ray.x)) {
		face = ray.z < 0. ? 0. : 2.;
		uv = vec2(ray.z < 0. ? ray.x : -ray.x, -ray.y) / max(.001,abs(ray.z));
	} else {
		face = ray.x > 0. ? 1. : 3.;
		uv = vec2(ray.x > 0. ? ray.z : -ray.z, -ray.y) / max(.001,abs(ray.x));
	}
	float inset = exp2(lod) / float(textureSize(strip,0).y);
	uv = clamp(uv*.5+.5,vec2(inset),vec2(1.-inset));
	return textureLod(strip,vec2((uv.x+face)*.25,uv.y),lod).rgb;
}
