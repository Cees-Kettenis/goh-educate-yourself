shader_type spatial;
render_mode unshaded;
uniform bool reduced_motion = false;
varying vec2 pos;
void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
float hash(vec2 p){return fract(sin(dot(p,vec2(81.2,31.8)))*723.12);}
void fragment(){
	float clock = reduced_motion ? 0.0 : TIME;
	float depth=smoothstep(0.,1.,SCREEN_UV.y);
	vec3 sea=mix(vec3(0.37,0.87,0.88),vec3(0.035,0.63,0.81),depth);
	vec2 p=pos;
	p.x+=sin(p.y*1.5+clock*0.48)*0.14;
	p.y+=sin(p.x*0.93+clock*0.38)*0.15;
	vec2 g=p*vec2(.65,1.35);
	float k=hash(floor(g));
	vec2 f=fract(g)-0.5;
	float wave=1.-smoothstep(0.04,0.065,length(vec2((f.x-.33*(k-.5))*.22/(.5+k),f.y+0.4*(k-.5))));
	sea+=wave*(0.065+0.07*cos(clock*1.7+k*30.));
	sea+=0.018*sin(p.y*3.+sin(p.x*2.));
	ALBEDO=sea;
}
