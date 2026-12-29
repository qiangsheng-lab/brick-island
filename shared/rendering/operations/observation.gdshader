shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Map-space texture: the same cell stays in view when panning or zooming.
// Channels encode vision, selected range, and the reach of known contacts.
uniform sampler2D chart : filter_linear, repeat_disable;
uniform float extent = 64.0;
varying vec2 map_uv;

void vertex(){
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	map_uv = (pos.xz + vec2(.5)) / extent;
}

void fragment(){
	vec3 bands = texture(chart, map_uv).rgb;
	vec3 ink = COLOR.rgb;
	float gray = dot(ink, vec3(.27, .59, .14));
	vec3 cool = mix(ink, vec3(gray * .52,gray * .78,gray * 1.04),.54);
	cool = cool * vec3(.68,.74,.88) + vec3(.032,.049,.078);
	vec3 paint = mix(cool,ink,.125+.875*bands.r);
	paint = mix(paint, vec3(.98,.55,.19),bands.g*.53);
	ALBEDO = mix(paint, vec3(.96,.09,.13),bands.b*.77);
	ROUGHNESS = .87;
}
