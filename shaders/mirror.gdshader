shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D scene : source_color, filter_linear, repeat_disable;
uniform vec2 size_mm;
uniform float radius;
void fragment() {
	vec2 edge = abs(UV - .5) * size_mm - .5 * size_mm + radius;
	float d = length(max(edge, vec2(0.))) + min(max(edge.x, edge.y), 0.) - radius;
	if (d > 0.) { discard; }
	vec3 road = texture(scene,vec2(1.-UV.x, UV.y)).rgb;
	ALBEDO = road * mix(1., .6, smoothstep(-2., 0., d));
}
