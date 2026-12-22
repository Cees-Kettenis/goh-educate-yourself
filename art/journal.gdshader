shader_type canvas_item;
uniform sampler2D borders : filter_nearest;
void fragment() {
	float id = texture(borders, UV).r;
	COLOR = id < .001 ? vec4(.52,.85,.88,1.) : vec4(.99,.88,.64,1.);
}
