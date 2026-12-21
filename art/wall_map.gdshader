shader_type spatial;
render_mode unshaded;
uniform sampler2D borders : filter_nearest;
uniform sampler2D pins : source_color, filter_nearest;
void fragment() {
    float id = texture(borders, UV).r * 255.;
    ALBEDO = texture(pins,vec2((id+.5)/256.,.5)).rgb;
}
