shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 metres;
void vertex() { metres = VERTEX.xz; }
void fragment() {
	vec2 grid = metres / vec2(1.85,.88);
	grid.x += .5 * mod(floor(grid.y),2.);
	vec2 cell = floor(grid);
	float variation = fract(sin(dot(cell, vec2(17.13,53.77)))*4397.13);
	vec2 edge = min(fract(grid),1.-fract(grid)) * vec2(1.85,.88);
	float joint = smoothstep(.012, .021 + max(fwidth(metres.x),fwidth(metres.y))*.65, min(edge.x,edge.y));
	joint = mix(joint, .94, smoothstep(.07,.42,max(fwidth(metres.x),fwidth(metres.y))));
	float fleck = dot(texture(grain,metres/3.8).rgb,vec3(.25,.53,.22));
	ALBEDO = vec3(.48,.485,.46) * (.77 + .095*variation + .34*fleck) * mix(.68,1.,joint);
	ROUGHNESS = .80;
}
