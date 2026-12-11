shader_type canvas_item;
// Terrain detail for every ground, zone, paint and road layer.
// Adds track-anchored variation so 16-pixel tiles stop repeating, surface-specific detail,
// rain darkening, and rain puddles (water on paved roads, mud on dirt).
// The puddle field matches RR_Puddles.field() in scripts/puddles.gd, which drives the grip and
// spray, so what the player sees is what the tires feel.

// 0 asphalt, 1 dirt, 2 sand, 3 grass, 4 snow, 5 ice
uniform int kind = 0;
// The atlas's plain body colour; detail on paved roads applies only near it, leaving kerbs and
// painted lines untouched.
uniform vec3 body_color = vec3(0.24, 0.21, 0.27);
uniform float detail : hint_range(0.0, 1.0) = 1.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float seconds = 0.0;
uniform vec3 sky = vec3(0.55, 0.62, 0.72);
// The track node's canvas position, so the field is in track-local pixels like the physics.
uniform vec2 origin = vec2(0.0);

varying vec2 local_pixel;

void vertex() {
	// Tile layers draw in quadrants that each have their own local origin, so VERTEX alone
	// would shift the field at every quadrant edge. World position is continuous.
	local_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - origin;
}

uint hash2(ivec2 q, uint salt) {
	uint h = uint(q.x) * 374761393u + uint(q.y) * 668265263u + salt * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return h ^ (h >> 16u);
}

float rand(ivec2 q, uint salt) {
	return float(hash2(q, salt) & 16777215u) / 16777216.0;
}

float value_noise(vec2 p, float cell, uint salt) {
	vec2 g = p / cell;
	vec2 i = floor(g);
	vec2 f = g - i;
	f = f * f * (3.0 - 2.0 * f);
	ivec2 c = ivec2(i);
	float a = rand(c, salt);
	float b = rand(c + ivec2(1, 0), salt);
	float d = rand(c + ivec2(0, 1), salt);
	float e = rand(c + ivec2(1, 1), salt);
	return mix(mix(a, b, f.x), mix(d, e, f.x), f.y);
}

float puddle_field(vec2 p) {
	return value_noise(p, 44.0, 1u) * 0.65 + value_noise(p, 17.0, 2u) * 0.35;
}

void fragment() {
	vec4 c = COLOR;
	if (c.a > 0.0) {
		vec2 p = floor(local_pixel);
		ivec2 q = ivec2(p);
		float macro = value_noise(p, 96.0, 3u);
		float speck = rand(q, 4u);
		bool body = kind != 0 || distance(c.rgb, body_color) < 0.11;
		float amount = detail * (body ? 1.0 : 0.0);
		// Broad light and colour drift so repeated tiles read as one surface.
		c.rgb *= 1.0 + (macro - 0.5) * 0.12 * amount;
		if (kind == 0) {
			// Aggregate speckle and the odd resurfaced patch.
			c.rgb += (speck > 0.94 ? 0.05 : (speck < 0.06 ? -0.04 : 0.0)) * amount;
			float patch = value_noise(p, 40.0, 5u);
			c.rgb = mix(c.rgb, c.rgb * vec3(0.9, 0.9, 0.94), step(0.8, patch) * 0.6 * amount);
			// Rectangular repair patches cut on a 48-pixel grid, newer (darker) or older (paler).
			ivec2 block = ivec2(floor(p / 48.0));
			float pick = rand(block, 23u);
			if (pick > 0.86) {
				vec2 inner = mod(p, 48.0);
				vec2 lo = vec2(4.0 + floor(rand(block, 24u) * 10.0), 4.0 + floor(rand(block, 25u) * 10.0));
				vec2 hi = lo + vec2(16.0 + floor(rand(block, 26u) * 14.0), 10.0 + floor(rand(block, 27u) * 12.0));
				float inside = step(lo.x, inner.x) * step(inner.x, hi.x) * step(lo.y, inner.y) * step(inner.y, hi.y);
				float rim = inside * (1.0 - step(lo.x + 1.0, inner.x) * step(inner.x, hi.x - 1.0) * step(lo.y + 1.0, inner.y) * step(inner.y, hi.y - 1.0));
				float tone = pick > 0.93 ? 0.86 : 1.07;
				c.rgb = mix(c.rgb, c.rgb * tone, inside * 0.85 * amount);
				c.rgb -= rim * 0.035 * amount;
			}
			// Hairline cracks along the ridges of a noise field.
			float crack_field = value_noise(p + vec2(value_noise(p, 9.0, 28u) * 6.0), 34.0, 29u);
			float crack = 1.0 - smoothstep(0.0, 0.012, abs(crack_field - 0.5));
			float crack_zone = step(0.72, value_noise(p, 120.0, 30u));
			c.rgb -= crack * crack_zone * 0.045 * amount * (1.0 - 0.5 * wetness);
			// Dark, slightly glossy oil drips, sparse and mostly near the middle of the lane.
			ivec2 drip_cell = ivec2(floor(p / 26.0));
			if (rand(drip_cell, 32u) > 0.975) {
				vec2 drip_centre = (vec2(drip_cell) + 0.3 + 0.4 * vec2(rand(drip_cell, 33u), rand(drip_cell, 34u))) * 26.0;
				float radius = 3.0 + rand(drip_cell, 35u) * 4.0 + (value_noise(p, 3.0, 31u) - 0.5) * 2.5;
				float stain = 1.0 - smoothstep(radius - 1.0, radius, distance(p + 0.5, drip_centre));
				c.rgb = mix(c.rgb, c.rgb * vec3(0.66, 0.64, 0.72), stain * 0.45 * amount);
			}
		} else if (kind == 1) {
			// Pebbles, clods and damp hollows.
			c.rgb += (speck > 0.965 ? 0.07 : (speck < 0.04 ? -0.07 : 0.0)) * amount;
			c.rgb *= 1.0 - smoothstep(0.55, 0.85, value_noise(p, 56.0, 6u)) * 0.12 * amount;
		} else if (kind == 2) {
			// Wind ripples that wander with the dunes.
			float ripple = sin((p.x * 0.55 + p.y * 0.2 + value_noise(p, 60.0, 7u) * 24.0) * 0.9);
			c.rgb *= 1.0 + step(0.6, ripple) * 0.05 * amount - step(ripple, -0.75) * 0.04 * amount;
		} else if (kind == 3) {
			// Calm the tile's high-frequency speckle toward its body colour, keeping broad
			// variation, so the cars and road read first.
			vec3 calm = body_color * (0.93 + macro * 0.14);
			c.rgb = mix(c.rgb, calm, 0.55 * amount);
			// Mowing stripes and clumps, as at a maintained circuit.
			float stripe = mod(floor((p.x + p.y) / 32.0), 2.0);
			c.rgb *= 1.0 + (stripe - 0.5) * 0.1 * amount;
			c.rgb *= 1.0 - step(0.78, value_noise(p, 22.0, 8u)) * 0.08 * amount;
		} else if (kind == 4) {
			// Blue hollows and sparkle that twinkles.
			c.rgb = mix(c.rgb, c.rgb * vec3(0.86, 0.9, 1.0), smoothstep(0.55, 0.9, macro) * amount);
			float twinkle = rand(q, uint(floor(seconds * 2.0)) + 9u);
			c.rgb = mix(c.rgb, vec3(1.0), step(0.9975, twinkle) * amount);
		} else if (kind == 5) {
			// A slow sheen sweeping across polished ice.
			float band = fract((p.x - p.y) / 220.0 + macro * 0.35 - seconds * 0.02);
			c.rgb += smoothstep(0.0, 0.04, band) * (1.0 - smoothstep(0.04, 0.09, band)) * 0.16 * amount;
			c.rgb += step(0.996, speck) * 0.2 * amount;
		}
		// Rain darkens porous surfaces; snow and ice are unchanged.
		if (kind < 4) {
			c.rgb *= 1.0 - (kind == 0 ? 0.18 : 0.24) * wetness;
			if (kind == 0) {
				float glossy = smoothstep(0.45, 0.92, value_noise(p, 36.0, 10u));
				c.rgb = mix(c.rgb, c.rgb + vec3(0.045, 0.055, 0.07), wetness * glossy);
			}
		}
		// Puddles fill the lowest spots as rain builds up: water on paved roads, mud on dirt.
		// Kerbs and painted lines stay above the water; the road's grain is flooded over.
		bool floodable = kind == 1 || (distance(COLOR.rgb, body_color) < 0.3 && max(COLOR.r, max(COLOR.g, COLOR.b)) < 0.6);
		if ((kind == 0 || kind == 1) && puddles > 0.0 && floodable) {
			float field = puddle_field(p);
			float threshold = 1.0 - 0.32 * puddles;
			if (field >= threshold) {
				float depth = smoothstep(threshold, threshold + 0.1, field);
				// The field one pixel up-left tells which shore faces the light.
				float lit = puddle_field(p - vec2(1.0)) < threshold ? 1.0 : 0.0;
				float shade = puddle_field(p + vec2(1.0)) < threshold ? 1.0 : 0.0;
				if (kind == 0) {
					// A dark mirror: the road shows faintly underneath and the sky lies on top,
					// stronger toward the deep middle.
					vec3 water = mix(COLOR.rgb * 0.38, sky * 0.62, 0.32 + depth * 0.22);
					// Soft streaks of reflected cloud drifting slowly across.
					float cloud = value_noise(p + vec2(seconds * 4.0, seconds * 1.5), 30.0, 17u);
					water += smoothstep(0.55, 0.85, cloud) * sky * 0.12 * depth;
					// Wet shoreline: a bright lip on the lit side, a dark one opposite.
					water += lit * vec3(0.16, 0.18, 0.2);
					water -= shade * 0.06;
					// Rain rings: each 14-pixel cell starts a ripple on its own beat.
					ivec2 cell = ivec2(floor(p / 14.0));
					float phase = fract(seconds * 0.9 + rand(cell, 11u));
					vec2 centre = (vec2(cell) + 0.2 + 0.6 * vec2(rand(cell, 12u), rand(cell, 13u))) * 14.0;
					float ring = abs(distance(p + 0.5, centre) - 1.0 - phase * 6.0);
					water += (1.0 - smoothstep(0.35, 0.9, ring)) * (1.0 - phase) * 0.13 * rain * step(0.4, rand(cell, 14u));
					// Sparse glints of light catching the surface.
					water += step(0.997, rand(q + ivec2(int(seconds * 2.0), 0), 15u)) * 0.22 * depth;
					c.rgb = water;
				} else {
					// Churned mud: dark and glossy with standing water in the deepest ruts.
					vec3 mud = mix(c.rgb * 0.7, vec3(0.2, 0.13, 0.08), 0.65);
					float churn = value_noise(p, 6.0, 18u);
					mud *= 0.9 + churn * 0.2;
					mud = mix(mud, mix(mud, sky * 0.45, 0.4), smoothstep(0.6, 1.0, depth) * step(0.55, churn));
					mud += lit * vec3(0.08, 0.06, 0.04);
					mud -= shade * 0.04;
					mud += step(0.99, rand(q + ivec2(0, int(seconds * 1.5)), 16u)) * 0.12;
					c.rgb = mud;
				}
			}
		}
	}
	COLOR = c;
}
