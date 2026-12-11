shader_type canvas_item;
// Paint respray, finish and stripes on pre-rendered directional frames. There is no authored
// paint mask, so paint is detected from saturated, reasonably bright pixels: glass, tires and
// dark trim stay untouched. body_angle is the car's axis inside the displayed frame.
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float finish_strength : hint_range(0.0,0.25) = 0.10;
uniform int paint = 0;          // 0 factory, 1-11 hue targets, 12 black, 13 white, 14 gunmetal
uniform float paint_hue = 0.0;
uniform int finish = 0;         // 0 factory, 1 gloss, 2 metallic, 3 pearl, 4 matte, 5 chrome
uniform int stripes = 0;        // 0 none, 1 center, 2 twin, 3 side, 4 hood band, 5 two-tone
uniform vec4 stripe_color : source_color = vec4(1.0);
uniform float body_angle = 0.0;
uniform vec2 body_half = vec2(10.0, 5.0);
// 0 pristine .. 1 wrecked: scuffs, dents and soot appear on the body as condition drops.
uniform float damage : hint_range(0.0, 1.0) = 0.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

vec3 rgb2hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

float texel_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 src = COLOR;
	vec3 hsv = rgb2hsv(src.rgb);
	float paint_mask = smoothstep(0.16, 0.34, hsv.y) * smoothstep(0.14, 0.3, hsv.z) * step(0.5, src.a);
	float body_mask = smoothstep(0.1, 0.22, hsv.z) * step(0.5, src.a);
	vec2 texel = floor(local_pos) + 0.5;
	vec2 axis = vec2(cos(body_angle), sin(body_angle));
	vec2 across_axis = vec2(-axis.y, axis.x);
	float along = dot(texel, axis) / max(body_half.x, 1.0);
	float across = dot(texel, across_axis) / max(body_half.y, 1.0);
	vec3 color = src.rgb;
	if (paint > 0) {
		vec3 sprayed = hsv;
		if (paint <= 11) {
			sprayed.x = paint_hue;
			sprayed.y = max(hsv.y, 0.55);
		} else if (paint == 12) {
			sprayed = vec3(hsv.x, hsv.y * 0.15, hsv.z * 0.32);
		} else if (paint == 13) {
			sprayed = vec3(hsv.x, 0.06, 0.62 + hsv.z * 0.38);
		} else {
			sprayed = vec3(0.6, 0.08, hsv.z * 0.62);
		}
		color = mix(color, hsv2rgb(sprayed), paint_mask);
	}
	float stripe = 0.0;
	float a = abs(across);
	if (stripes == 1) stripe = step(a, 0.2);
	else if (stripes == 2) stripe = step(0.1, a) * step(a, 0.32);
	else if (stripes == 3) stripe = step(0.6, a) * step(a, 0.8);
	else if (stripes == 4) stripe = step(0.18, along) * step(along, 0.42);
	else if (stripes == 5) stripe = step(across, 0.0) * 0.7;
	color = mix(color, stripe_color.rgb * (0.65 + 0.35 * rgb2hsv(src.rgb).z), clamp(stripe, 0.0, 1.0) * paint_mask);
	// Light comes from the top-left of the screen for every car, so the highlight stays put as cars turn.
	vec2 screen_norm = texel / max(body_half.x, 1.0);
	float highlight = smoothstep(0.15, 0.85, dot(screen_norm, vec2(-0.6, -0.8)));
	if (finish == 1) {
		color += vec3(0.20) * highlight * body_mask;
	} else if (finish == 2) {
		color = mix(color, (color - 0.5) * 1.25 + 0.5, paint_mask);
		color += (vec3(0.14) * highlight + vec3(0.07) * step(0.86, texel_hash(texel))) * paint_mask;
	} else if (finish == 3) {
		vec3 shifted = rgb2hsv(color);
		shifted.x = fract(shifted.x + 0.07 * sin(along * 3.0 + across * 2.0));
		color = mix(color, hsv2rgb(shifted), paint_mask) + vec3(0.12) * highlight * paint_mask;
	} else if (finish == 4) {
		vec3 dull = rgb2hsv(color);
		dull.y *= 0.72;
		dull.z = mix(dull.z, 0.5, 0.18);
		color = mix(color, hsv2rgb(dull), body_mask);
	} else if (finish == 5) {
		float l = dot(color, vec3(0.3, 0.59, 0.11));
		float band = 0.5 + 0.5 * sin((along - across) * 4.0);
		vec3 chrome = mix(vec3(0.32, 0.35, 0.4), vec3(0.95, 0.97, 1.0), clamp(l * 0.6 + band * 0.5, 0.0, 1.0));
		color = mix(color, chrome, paint_mask) + vec3(0.18) * highlight * paint_mask;
	}
	if (damage > 0.0) {
		// Body-anchored scuffs (pale scratches), dents (dark patches) and soot toward the rear.
		vec2 cell = floor(vec2(along * 4.0, across * 3.0));
		float pick = texel_hash(cell + 7.0);
		float dent = step(1.0 - damage * 0.55, pick) * body_mask;
		color = mix(color, color * 0.55, dent * 0.8);
		float scratch = step(1.0 - damage * 0.18, texel_hash(texel + 3.0)) * body_mask;
		color = mix(color, vec3(0.78, 0.76, 0.72), scratch * 0.7);
		float soot = smoothstep(0.2, 1.0, -along) * smoothstep(0.4, 1.0, damage) * body_mask;
		color = mix(color, color * 0.45, soot * 0.6);
	}
	float sheen_band = pow(max(0.0, 1.0 - abs(UV.y - 0.32) * 6.0), 3.0);
	float sheen = finish == 4 ? 0.0 : sheen_band * wetness * finish_strength * src.a;
	color = mix(color, vec3(0.75, 0.84, 0.93), sheen);
	COLOR = vec4(clamp(color, 0.0, 1.0), src.a);
}
