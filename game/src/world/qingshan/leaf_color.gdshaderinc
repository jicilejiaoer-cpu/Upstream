// Both the distant crown atlas and the walkable branch clusters use the same leaf pigments.
vec3 leaf_pigment(vec3 sample_rgb) {
	float value = dot(sample_rgb, vec3(.24,.63,.13));
	vec3 pigment = mix(vec3(.13,.205,.165), vec3(.39,.47,.32), smoothstep(.12,.67,value));
	return mix(pigment,sample_rgb,.18);
}
