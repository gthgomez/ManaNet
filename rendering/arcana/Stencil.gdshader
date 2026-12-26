shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float value = max(COLOR.r,max(COLOR.g,COLOR.b));
	COLOR.a *= smoothstep(.27,.58,value);
}
