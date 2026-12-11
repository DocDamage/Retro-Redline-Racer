shader_type canvas_item;
render_mode unshaded;
// Per-view colour grade over the race world, below the HUD. Reads the screen once.
// grade: 1 arcade (punchy contrast and saturation), 2 warm sunset, 3 cool night,
// 4 rain wash (desaturated, lifted blacks, blue-green cast).

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform int grade = 1;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

vec3 saturate_color(vec3 c, float amount) {
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	return mix(vec3(luma), c, amount);
}

vec3 contrast(vec3 c, float amount) {
	return (c - 0.5) * amount + 0.5;
}

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	vec3 g = c;
	if (grade == 1) {
		g = saturate_color(contrast(c, 1.12), 1.25);
	} else if (grade == 2) {
		g = contrast(c, 1.06);
		g *= vec3(1.08, 0.97, 0.84);
		g = mix(g, g + vec3(0.06, 0.02, -0.02), smoothstep(0.4, 1.0, dot(c, vec3(0.333))));
		g = saturate_color(g, 1.1);
	} else if (grade == 3) {
		g = contrast(c, 1.1);
		g = mix(g * vec3(0.84, 0.95, 1.14), g, smoothstep(0.55, 1.0, dot(c, vec3(0.333))));
		g = saturate_color(g, 0.92);
	} else if (grade == 4) {
		g = saturate_color(c, 0.7);
		g = g * 0.9 + vec3(0.035, 0.05, 0.06);
		g *= vec3(0.95, 1.0, 1.04);
	}
	COLOR = vec4(mix(c, clamp(g, 0.0, 1.0), strength), 1.0);
}
