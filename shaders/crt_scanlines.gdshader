shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float scanline = step(2.0, mod(floor(FRAGCOORD.y), 3.0));
	vec2 edge = abs(UV * 2.0 - 1.0);
	float vignette = smoothstep(0.55, 1.65, dot(edge, edge));
	COLOR = vec4(0.01, 0.025, 0.04, scanline * 0.11 + vignette * 0.06);
}
