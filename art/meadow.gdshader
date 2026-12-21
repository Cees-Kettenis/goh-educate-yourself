shader_type spatial;
render_mode cull_disabled;
uniform vec3 grass : source_color;
uniform vec3 shadow_tint : source_color;
varying vec2 land;
void vertex() {
	land = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
float grain(vec2 p) {
	return fract(sin(dot(p,vec2(41.52,79.31)))*853.77);
}
void fragment() {
	vec2 p = land*.68 + vec2(sin(land.y*1.3),cos(land.x*1.45))*.21;
	float light = sin(p.y*3.+sin(p.x*2.))+cos(p.x*1.5)+sin(p.y*.8+p.x);
	float band = smoothstep(-1.5,1.,floor(light*1.8)*.55);
	vec2 cell = p * vec2(3.,5.);
	float spot = 1.-smoothstep(.12,.24,length(fract(cell)-.5));
	ALBEDO = mix(shadow_tint,grass,.47+.34*band)+.055*spot*step(.82,grain(floor(cell)));
	ROUGHNESS = 1.;
}
