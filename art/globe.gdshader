shader_type spatial;
render_mode unshaded;

uniform sampler2D borders : filter_linear, repeat_enable;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 p = normalize(local);
	vec2 uv = vec2(0.5 + atan(p.x, p.z) / TAU, 0.5 - asin(clamp(p.y, -1., 1.)) / PI);
	ivec2 size = textureSize(borders, 0);
	uv.y = clamp(uv.y, 0.5 / float(size.y), 1. - 0.5 / float(size.y));
	// The country ID is discrete. Only the two distance fields may be filtered.
	ivec2 cell = ivec2(uv * vec2(size)) % size;
	float id = texelFetch(borders, cell, 0).r;
	vec2 distances = texture(borders, uv).gb * 255.;
	float coast = (distances.x - 128.) / 31.;
	float border = distances.y / 63.;
	float aa = clamp(length(fwidth(p)) * float(size.x) / TAU * .43, .18, 1.25);
	vec3 land = texture(palette, vec2((id * 255. + .5) / 256., .5)).rgb;
	float edge = min(coast, border);
	land = mix(vec3(.088, .29, .33), land, smoothstep(.65, .72 + aa * 1.6, edge));
	vec3 sea = mix(vec3(.005, .23, .54), vec3(.012, .63, .82), smoothstep(-1., .8, NORMAL.y));
	vec2 grid = abs(fract(uv * vec2(24., 12.) + .5) - .5);
	sea += .055 * (1. - smoothstep(.004, .014, min(grid.x, grid.y)));
	sea = mix(sea, vec3(.39, .89, .86), smoothstep(-1.55 - aa, -1.55 + aa, coast));
	vec3 col = mix(sea, land, smoothstep(-aa, aa, coast));
	float lit = dot(normalize(NORMAL), normalize(vec3(-.45, .66, .85)));
	float rim = pow(1. - clamp(NORMAL.z, 0., 1.), 2.8);
	ALBEDO = col * (.65 + .42 * lit) + vec3(.16, .48, .56) * rim;
}
