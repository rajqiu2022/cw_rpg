shader_type canvas_item;
render_mode unshaded;

uniform sampler2D detail : source_color, filter_linear, repeat_enable;
uniform sampler2D bed_detail : source_color, filter_linear, repeat_enable;
uniform sampler2D bank_data : filter_linear, repeat_disable;
uniform vec4 bounds_px;
uniform vec4 shallow : source_color;
uniform vec4 deep : source_color;
uniform float speed;
uniform float spacing;
uniform bool tidal;
uniform bool sheltered;
varying vec2 foot;
varying float opacity;

void vertex() {
	foot = VERTEX;
	opacity = COLOR.a;
}

float grain(vec2 px) {
	return dot(texture(detail, px).rgb, vec3(0.25, 0.55, 0.20));
}

float wavelets(vec2 p, vec2 axis) {
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x))) / (spacing * 0.54);
	float phase = 6.28 * q.x + 2.8 * sin(q.y * 1.7 + sin(q.x * 0.6)) + 13.0 * grain(p / 142.0);
	float patches = sin(q.y * 2.7 + q.x * 1.1) * cos(q.x * 1.9 - q.y * 0.6);
	return smoothstep(0.52, 1.0, cos(phase)) * smoothstep(-0.1, 0.72, patches);
}

void fragment() {
	vec3 bank = texture(bank_data, (foot - bounds_px.xy) / bounds_px.zw).rgb;
	float depth = smoothstep(0.02, 1.0, bank.r);
	vec2 direction = bank.gb * 2.0 - 1.0;
	vec2 velocity = direction * speed * mix(0.24, 1.0, depth);
	// Blend neighbouring packets of travelling detail to let currents turn and
	// change speed without stretching a single texture further every second.
	float a = fract(TIME * 0.14);
	float b = fract(a + 0.5);
	vec2 tile = vec2(spacing * 4.7, spacing * 3.1);
	vec2 uv = foot / tile;
	float blend = abs(2.0 * a - 1.0);
	float surface = mix(grain(uv - velocity * a / (0.14 * tile)),
	                    grain(uv - velocity * b / (0.14 * tile) + vec2(0.37, 0.61)), blend);
	float bed = dot(texture(bed_detail, foot / 275.0).rgb, vec3(0.25, 0.55, 0.20));
	depth = clamp(depth + (bed - 0.43) * 0.65 * depth * (1.0 - depth), 0.0, 1.0);
	vec3 color = mix(shallow.rgb, deep.rgb, depth);
	color *= 0.94 + (bed - 0.4) * (1.0 - depth) * (sheltered ? 0.48 : 0.95);
	color += (surface - 0.38) * (sheltered ? 0.39 : 0.91);
	// Broken glints travel with the current. Coastal shelves also take longer,
	// shoreward-moving swells that break up as they reach the shallows.
	float glitter = smoothstep(0.49, 0.72, surface);
	color += vec3(0.14, 0.17, 0.16) * glitter;
	// Use a fixed wave axis; packet travel can bend independently of it.
	vec2 axis = abs(bounds_px.z) > bounds_px.w ? vec2(0.94, 0.34) : vec2(0.28, 0.96);
	float crests = mix(wavelets(foot - velocity * a / 0.14, axis),
	                   wavelets(foot - velocity * b / 0.14 + vec2(17.0, 38.0), axis), blend);
	color += vec3(0.09, 0.11, 0.11) * crests * (sheltered ? 0.20 : 0.68) * mix(0.38, 1.0, depth);
	if (tidal) {
		vec2 front = foot / spacing;
		float breaker = 1.0 - smoothstep(0.1, 0.75, bank.r);
		float phase = bank.r * 13.0 + TIME * 1.45 + 1.8 * sin(front.x * 0.83 + front.y * 0.49);
		float crest = smoothstep(0.73, 0.99, cos(phase));
		color += vec3(0.19, 0.23, 0.21) * crest * breaker * smoothstep(0.28, 0.58, surface);
	}
	COLOR = vec4(color, opacity);
}
