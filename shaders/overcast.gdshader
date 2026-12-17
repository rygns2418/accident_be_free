shader_type sky;

float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

float cloud(vec2 p) {
	vec2 f=fract(p),i=floor(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}

void sky() {
	float h=max(0.,EYEDIR.y);
	vec2 p=EYEDIR.xz*2.2/(h+.13);
	float c=0.;
	float a=.55;
	for(int k=0;k<5;k++){
		c+=a*cloud(p);
		p=mat2(vec2(1.72,1.16),vec2(-1.16,1.72))*p;
		a*=.5;
	}
	vec3 sky=mix(vec3(.44,.49,.56),vec3(1.63,1.62,1.54),smoothstep(.16,.92,c));
	COLOR=mix(vec3(.99,.98,.92),sky,smoothstep(0.,.28,h));
}
