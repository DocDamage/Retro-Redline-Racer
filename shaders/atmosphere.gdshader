shader_type canvas_item;
render_mode unshaded;

// World-anchored cloud shadows and fog. Does not read the screen texture, so it stacks
// safely with rain and CRT layers without a BackBufferCopy.
uniform vec2 view_size = vec2(640.0, 480.0);
uniform vec2 world_origin = vec2(0.0);
uniform vec2 world_x = vec2(1.0, 0.0);
uniform vec2 world_y = vec2(0.0, 1.0);
uniform vec2 drift = vec2(0.0);
uniform vec4 tint : source_color = vec4(0.1, 0.12, 0.16, 1.0);
uniform float strength = 0.0;
uniform float coverage = 0.5;
uniform float feature_size = 260.0;
uniform int octaves = 1;
uniform float cell = 4.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 pixel = UV * view_size;
	vec2 world = world_origin + world_x * pixel.x + world_y * pixel.y;
	// Snap to a world grid so patches keep crisp pixel edges and do not shimmer as the camera moves.
	world = floor((world + drift) / cell) * cell;
	vec2 p = world / feature_size;
	float total = 0.0;
	float weight = 0.0;
	float amplitude = 1.0;
	for (int i = 0; i < 3; i++) {
		if (i >= octaves) break;
		total += value_noise(p) * amplitude;
		weight += amplitude;
		amplitude *= 0.5;
		p = p * 2.03 + vec2(17.1, 9.7);
	}
	float n = total / max(weight, 0.001);
	float mask = smoothstep(1.0 - coverage - 0.07, 1.0 - coverage + 0.07, n);
	COLOR = vec4(tint.rgb, strength * mask);
}
