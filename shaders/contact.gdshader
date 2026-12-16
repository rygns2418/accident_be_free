shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
	vec2 d = abs(UV-.5)*2.;
	float r = length(max(d-vec2(.49,.57),vec2(0.)));
	ALBEDO = vec3(0.008, 0.012, 0.018);
	ALPHA = .57*(1.0-smoothstep(.015,.425,r));
}
