shader_type canvas_item;
render_mode unshaded;

// Mask channels describe roof tile, lime/earth walls and timber openings. Each
// parcel keeps its material family when the house receives an extension.
uniform sampler2D building_zones : filter_linear, repeat_disable;
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
varying vec4 parcel;

void vertex() {
	parcel = COLOR;
}

void fragment() {
	vec4 etch = texture(TEXTURE, UV);
	float kind = floor(parcel.g * 4.0 + 0.5);
	vec3 area = texture(building_zones, vec2((kind + UV.x) / 5.0, UV.y)).rgb;
	float light = dot(etch.rgb, vec3(.30, .59, .11));
	vec3 cold = light * vec3(1.006, .998, .981);
	int palette = int(floor(parcel.r * 3.0 + 0.5));
	// Most tiled roofs stay charcoal or blue-grey. A few courtyards have clay tiles.
	vec3 tile = vec3(.21, .32, .35);
	vec3 wall = vec3(.93, .85, .70);
	vec3 timber = vec3(.46, .28, .15);
	if (palette == 1) {
		tile = vec3(.56, .29, .19);
		wall = vec3(.96, .90, .79);
		timber = vec3(.30, .34, .24);
	} else if (palette == 2) {
		tile = vec3(.24, .31, .30);
		wall = vec3(.86, .74, .56);
		timber = vec3(.45, .25, .16);
	} else if (palette == 3) {
		tile = vec3(.27, .35, .40);
		wall = vec3(.93, .89, .78);
		timber = vec3(.44, .30, .18);
	}
	if (kind >= 3.0) {
		wall = mix(wall, vec3(.94, .905, .82), .72); // Refinished lime plaster.
	}
	// Keep the contemporary brick wing and joined masonry of the new dwellings.
	vec3 painted = mix(cold, etch.rgb, 0.90);
	float tile_light = kind >= 3.0 ? .38 : .42;
	painted = mix(painted, tile + (light - tile_light) * .84, area.r);
	painted = mix(painted, wall + (light - .78) * .95, area.g);
	painted = mix(painted, timber + (light - .37) * .82, area.b);
	vec3 ink = mix(cold, clamp(painted, vec3(0.0), vec3(1.0)), warmth);
	vec3 weathering = mix(vec3(.77, .75, .71), vec3(1.0), parcel.b);
	COLOR = vec4(ink * weathering, etch.a * parcel.a);
}
