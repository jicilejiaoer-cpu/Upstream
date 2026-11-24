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
	vec3 tile = vec3(.25, .345, .36);
	vec3 wall = vec3(.91, .81, .63);
	vec3 timber = vec3(.49, .27, .135);
	if (palette == 1) {
		tile = vec3(.595, .305, .195);
		wall = vec3(.95, .885, .765);
		timber = vec3(.32, .34, .235);
	} else if (palette == 2) {
		tile = vec3(.295, .33, .31);
		wall = vec3(.83, .69, .50);
		timber = vec3(.48, .235, .15);
	} else if (palette == 3) {
		tile = vec3(.325, .365, .40);
		wall = vec3(.90, .86, .73);
		timber = vec3(.46, .30, .17);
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
