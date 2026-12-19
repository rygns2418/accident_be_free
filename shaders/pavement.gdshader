shader_type spatial;
uniform vec4 tint : source_color;
uniform bool pavers;
uniform bool road_coordinates = false;
uniform bool vertex_tint = false;
varying vec3 pos;
varying vec3 normal_world;
void vertex() {
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float hash21(vec2 p){
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}
void fragment(){
	vec2 p=abs(normal_world.y)>.55 ? pos.xz : (abs(normal_world.x)>.55 ? pos.zy : pos.xy);
	float grain=noise(p*68.)-.5;
	float near_detail=1.-smoothstep(4.,19.,length(VERTEX));
	float base=(noise(p*.53)-.5)*.15+(noise(p*4.3)-.5)*.095;
	float value=1.+base+grain*near_detail*.28;
	if(pavers){
		vec2 tile=p*vec2(2.45,3.35);
		tile.x+=mod(floor(tile.y),2.)*.5;
		vec2 edge=abs(fract(tile)-.5);
		value+=near_detail*((hash21(floor(tile))-.5)*.14-.22*smoothstep(.471,.495,max(edge.x,edge.y)));
	}else{
		float patch=noise(p*vec2(.9,.14)+noise(p*1.1)*.23);
		value-=.075*smoothstep(.54,.59,patch);
		if(road_coordinates){
			// UV is lateral and longitudinal distance in metres on this road.
			float rut=abs(abs(mod(UV.x+1.8,3.6)-1.8)-.84);
			float wear=(1.-smoothstep(.07,.42,rut))*(.35+noise(UV*vec2(1.7,.1)));
			value-=.09*wear;
			vec2 panel=UV*vec2(.28,.058);
			float seam=1.-smoothstep(.0,.004,abs(fract(panel.y+noise(p*1.6)*.007)-.5));
			value-=seam*.32*near_detail;
			value+=.085*(noise(UV*vec2(3.,.08))-.5);
		}else{
			value-=.09*pow(abs(sin(p.x*1.51)),9.)*(.45+noise(p*.67));
		}
	}
	ALBEDO=(vertex_tint ? COLOR.rgb : tint.rgb)*value;
	ROUGHNESS=clamp(.76+base+grain*near_detail*.18,.45,1.);
	SPECULAR=.27;
}
