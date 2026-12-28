shader_type canvas_item;
// The cut-outs are cropped at the sides; the sleeves melt into the dark there instead of ending in a straight line.
void fragment() {
	COLOR.a *= smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
}
