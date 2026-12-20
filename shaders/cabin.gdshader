shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool night = false;
uniform bool hazard_lit = false;
varying vec3 mm;
void vertex() {
	mm = VERTEX * 1000.;
}

float grain(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * .1031);
	a += dot(a,a.yzx + 33.33);
	return fract((a.x+a.y)*a.z)-.5;
}

void fragment() {
	vec3 tint = COLOR.rgb;
	// Bake soft highlights into the folds. Do not let direct sunlight
	// through the roof blow out switch legends or a driver's dark adaptation.
	float along = mm.x + mm.z;
	float pore = grain(floor(vec2(along,mm.y+mm.z*.25)*1.45));
	if (UV.x > 4.5) {
		tint = hazard_lit ? vec3(1.,.50,.36) : tint * .70;
	} else if (UV.x > 3.5) {
		tint *= night ? 1. : .85;
	} else {
		if (UV.x > 2.5) {
			float t = mm.y - mm.z * step(abs(mm.x),815.)*.25;
			float vein = t + 1.8*sin(.015*along+.085*t) + .6*sin(.09*along-.27*t);
			tint *= 1.+.067*sin(vein*2.19)+.11*sin(vein*.67)+.21*pore;
		} else if (UV.x > 1.5) {
			tint *= .8 + .2*sin(along*.017)+ .1*cos(along*.062);
		} else if (UV.x > .5) {
			tint *= 1. + .26*pore;
		}
		tint *= night ? vec3(.32,.39,.52) : vec3(1.);
	}
	ALBEDO = tint;
}
