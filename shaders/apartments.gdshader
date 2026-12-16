shader_type spatial;
uniform vec4 tint : source_color;
varying vec3 wall;
varying vec3 n;
void vertex() {
	wall = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = vec2(abs(n.x) > .5 ? wall.z : wall.x, wall.y) / vec2(2.72,3.1);
	vec2 cell = abs(fract(uv) - .5);
	float shade = fract(sin(dot(floor(uv),vec2(12.71,63.51))) * 4321.123);
	float glass = (1.-smoothstep(.317,.355,cell.x))*(1.-smoothstep(.229,.255,cell.y));
	float mullion = 1.-smoothstep(.011,.026,cell.x);
	vec3 stucco = tint.rgb * (.93-.13*step(.448,cell.y));
	vec3 pane = mix(vec3(.14,.22,.26),vec3(.43,.54,.6),shade);
	ALBEDO = mix(stucco, pane, glass*(1.-.76*mullion)*(1.-abs(n.y)));
	ROUGHNESS = .77 - glass*.46;
	SPECULAR = .27;
}
