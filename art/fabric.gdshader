shader_type spatial;
// Draw repeat patterns in garment space so the fabric moves with the wearer.
uniform vec3 ground : source_color;
uniform vec3 trim : source_color;
uniform vec3 accent : source_color;
uniform int motif;
varying vec3 cloth;
void vertex(){cloth=VERTEX;}
float line(float value,float thickness){
	float aa=clamp(fwidth(value)*.6,.005,.15);
	return 1.-smoothstep(thickness-aa,thickness+aa,abs(value));
}
void fragment(){
	vec2 p=vec2(atan(cloth.x,cloth.z)*1.909859,cloth.y*4.);
	vec2 q=fract(p+.5)-.5;
	vec2 a=abs(q);
	float d=length(q);
	float angle=atan(q.y,q.x+.00001);
	float x=0.;
	float y=0.;
	if(motif==0){
		// Batik rosettes, wax dots and diagonal ribbons.
		float petal=.25+.098*cos(4.*angle);
		x=line(d-petal,.035)+line(d,.085)+line(length(a-.34),.053);
		y=line(d-petal*.62,.054)+line(a.x+a.y-.86,.044);
	}else if(motif==1){
		x=.53*(line(a.y,.17)+line(a.x,.17));
		y=.85*max(line(a.x-.31,.035),line(a.y-.31,.035));
	}else if(motif==2){
		x=line(a.x+a.y-.35,.072);
		y=line(a.x+a.y,.16)+line(a.x+a.y-.77,.05);
	}else if(motif==3){
		x=line(d,.205);
		y=line(length(a-.5),.11);
	}else if(motif==4){
		x=line(d-.17,.095+.085*cos(angle*5.));
		y=line(d,.086)+line(length(a-.5),.15);
	}else if(motif==5){
		x=line(a.x+a.y-.52,.048)+line(d,.093);
		y=line(max(a.x,a.y)-.19,.038);
	}else if(motif==6){
		x=line(length(vec2((a.x-.18)*1.8,q.y+a.x-.17)),.245);
		y=line(q.y-a.x+.18,.038);
	}else if(motif==7){
		x=line(q.y,.125);
		y=line(a.y-.33,.046);
	}else if(motif==8){
		x=line(q.y-.155*cos(q.x*6.283),.069);
		y=line(q.y+.27-.155*cos(q.x*6.283),.043);
	}else{
		x=line(a.y-.38,.067)+line(a.x+a.y-.22,.055);
		y=line(a.y-.265,.031)+line(max(a.x-.38,a.y),.133);
	}
	vec3 base=mix(mix(ground,trim,clamp(x,0.,1.)),accent,clamp(y,0.,1.));
	ALBEDO=mix(base,mix(ground,trim,.24),smoothstep(.17,.52,fwidth(p.y)));
	ROUGHNESS=.86;
}
