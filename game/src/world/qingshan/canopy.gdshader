shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_disable;
varying vec4 tree;
varying vec2 card;
varying float near_width;
varying vec3 crown_right;
varying vec3 crown_view;

void vertex() {
	tree = INSTANCE_CUSTOM;
	card = UV;
	vec3 root = MODEL_MATRIX[3].xyz;
	near_width = tree.w * (1.0 - smoothstep(38., 60., distance(INV_VIEW_MATRIX[3].xyz,root)));
	float width = length(MODEL_MATRIX[0].xyz);
	float height = length(MODEL_MATRIX[1].xyz);
	vec3 view = normalize(INV_VIEW_MATRIX[3].xyz - root);
	vec3 right = normalize(vec3(view.z + 0.00001, 0., -view.x));
	crown_right = right;
	crown_view = view;
	vec3 up = normalize(cross(view, right));
	float tilt = smoothstep(.28, .90, view.y);
	up = normalize(mix(vec3(0., 1., 0.), up, tilt));
	vec3 center = root + vec3(0., height*.47, 0.);
	vec3 world = center + right*VERTEX.x*width + up*(VERTEX.y-.5)*mix(height, width*.85, tilt);
	world += right * sin(TIME*1.3 + tree.z*35. + VERTEX.y*2.5)*VERTEX.y*height*.009;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.);
	// A canopy has a rounded, upward-facing crown even when its card faces the camera.
	vec3 normal = normalize(vec3(0., .88, 0.) + right*VERTEX.x*.78 + view*.25);
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * normal);
}

void fragment() {
	float cell = round(tree.x * 3.);
	vec2 sheet = vec2(mod(cell,2.),floor(cell/2.));
	vec2 uv = vec2(tree.z > .5 ? 1.-card.x : card.x, card.y);
	vec4 leaf = texture(foliage, (sheet + clamp(uv,.012,.988))*.5);
	ALPHA = leaf.a * (1.-near_width);
	ALPHA_SCISSOR_THRESHOLD = .38;
	ALBEDO = leaf.rgb * mix(vec3(.57,.67,.62),vec3(.82,.85,.77),tree.y) * mix(.78,1.00,1.-card.y);
	vec2 sphere = (card-vec2(.5,.47))*2.;
	vec3 crown = normalize(crown_right*sphere.x*.72 + vec3(0.,.39-sphere.y*.66,0.) + crown_view*sqrt(max(.04,1.-dot(sphere,sphere)))*.75);
	NORMAL = normalize(mat3(VIEW_MATRIX)*crown);
	ROUGHNESS = .92;
}
