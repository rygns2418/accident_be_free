shader_type spatial;

varying vec3 world_pos;
varying vec3 direction;
varying vec3 normal_world;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	direction = world_pos - CAMERA_POSITION_WORLD;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 n = abs(normal_world);
	bool wall = n.y < .35;
	vec2 p = wall ? vec2(n.x > n.z ? world_pos.z : world_pos.x,world_pos.y) : world_pos.xz;
	float dist = length(direction);
	float close = 1.-smoothstep(6.,46.,dist);
	vec3 paint = COLOR.rgb;
	// Small-scale mottling on concrete and painted steel. Fade at distance
	// so fine markings and signs do not shimmer in the rear-view mirrors.
	float grain = (hash(floor(p*37.))-.5)*.114*close;
	float stripes = (hash(floor(p*vec2(3.,.33)))-.5)*.05;
	vec3 result = paint*(1.+grain+stripes);
	float gloss = .0;
	if(wall) {
		vec3 view_dir = normalize(direction);
		float edge = pow(1.-abs(dot(view_dir,normal_world)),3.);
		float glazing = smoothstep(.04,.115,paint.b-paint.r)*(1.-smoothstep(.31,.42,paint.b));
		// A soft reflected skyline in recessed blue storefront glazing.
		vec3 ray = reflect(view_dir,normal_world);
		float sill = -.09+.16*hash(floor(ray.xz*8.));
		float sky = smoothstep(sill-.04,sill+.16,ray.y);
		result += glazing*(.06+.27*sky+.14*edge)*vec3(.71,.83,.92);
		gloss = .44*glazing;
		result *= .8+.2*smoothstep(.12,1.55,world_pos.y);
	}
	ALBEDO = result;
	ROUGHNESS = .84-gloss;
	SPECULAR = .23+gloss*.43;
}
