shader_type canvas_item;

uniform int water_body = 0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 still = texture(TEXTURE, UV);
	// Inside the painted stone rim, reflected sky is blue-green while lotus
	// leaves and reeds are yellow-green. Keep those foreground details still.
	vec2 basin = (UV - vec2(0.507, 0.537)) / vec2(0.351, 0.197);
	float wet = 1.0 - smoothstep(0.86, 1.0, length(basin));
	wet *= smoothstep(0.014, 0.048, still.b - still.r)
		 * (1.0 - smoothstep(0.076, 0.13, still.g - still.b));
	if (water_body == 1) {
		// The reed pool is a separate cutout. Exclude golden reeds and its
		// feathered shore before refracting the dim green reflections.
		wet = (1.0 - smoothstep(0.065, 0.13, still.r - still.b))
			* smoothstep(0.008, 0.035, still.g - still.r) * smoothstep(0.85, 1.0, still.a);
	}
	if (water_body == 2) {
		// Both arms of the bamboo ford belong to this single painting.
		// Blue-green water separates from the neutral rocks and wooden hulls.
		wet = smoothstep(0.018, 0.11, min(still.g, still.b) - still.r);
	}
	float wave = sin(UV.y * 188.0 + 1.8 * sin(UV.x * 74.0) - TIME * 1.8);
	vec2 shift = vec2(wave, 0.65 * sin(UV.x * 131.0 + TIME)) * TEXTURE_PIXEL_SIZE * 2.4;
	vec3 water = texture(TEXTURE, UV + shift).rgb + vec3(0.020, 0.028, 0.028) * wave;
	if (water_body == 3) {
		float middle = 0.12 + 0.78 * UV.y;
		float channel = 1.0 - smoothstep(0.055, 0.15, abs(UV.x - middle));
		float foam = smoothstep(0.50, 0.83, min(still.r, min(still.g, still.b)));
		wet = channel * max(foam, smoothstep(0.012, 0.085, min(still.g, still.b) - still.r)) * still.a;
		float surge = sin(dot(UV, vec2(66.0, 142.0)) - TIME * 5.4 + 1.5 * sin(UV.x * 173.0));
		vec2 falling = TEXTURE_PIXEL_SIZE * vec2(1.6, 3.2) * surge;
		water = texture(TEXTURE, UV - falling).rgb + vec3(0.052 * surge);
	}
	if (water_body == 2) {
		vec2 downstream = vec2(-0.35, 1.0) * TEXTURE_PIXEL_SIZE * 30.0;
		float phase = fract(TIME * 0.28);
		vec3 a = texture(TEXTURE, UV - phase * downstream).rgb;
		vec3 b = texture(TEXTURE, UV - fract(phase + 0.5) * downstream).rgb;
		vec3 drift = mix(a, b, abs(phase * 2.0 - 1.0));
		float open_water = smoothstep(0.04, 0.12, min(drift.g, drift.b) - drift.r);
		water = mix(water, drift, 0.57 * open_water);
	}
	COLOR = vec4(mix(still.rgb, water, wet), still.a) * tint;
}
