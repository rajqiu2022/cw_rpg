shader_type canvas_item;
render_mode unshaded;

// UV bounds of the displayed frame, including frames cut out of an atlas.
uniform vec4 cell = vec4(0.0, 0.0, 1.0, 1.0);
uniform float phase = 0.0;
uniform bool highlighted = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = (UV - cell.xy) / cell.zw;
	float beat = sin(TIME * 1.85 + phase);
	float weight = 1.0 - smoothstep(0.48, 0.84, p.y);
	float chest = exp(-14.0 * (p.y - 0.40) * (p.y - 0.40));
	float arm = smoothstep(0.06, 0.34, abs(p.x - 0.5));
	// Body settles over planted feet. Elbows and cuffs follow a later beat.
	p.y += 0.011 * beat * weight + 0.012 * sin(TIME * 1.85 + phase - 0.8) * arm * chest * weight;
	p.x += 0.008 * sin(TIME * 0.96 + phase) * weight - (p.x - 0.5) * chest * weight * beat * 0.038;
	vec2 low = cell.xy + TEXTURE_PIXEL_SIZE * 0.5;
	vec2 high = cell.xy + cell.zw - TEXTURE_PIXEL_SIZE * 0.5;
	vec2 uv = clamp(cell.xy + p * cell.zw, low, high);
	vec4 body = texture(TEXTURE, uv);
	if (highlighted) {
		vec2 dx = vec2(3.0 * TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 dy = vec2(0.0, 3.0 * TEXTURE_PIXEL_SIZE.y);
		float edge = max(max(texture(TEXTURE, clamp(uv + dx, low, high)).a, texture(TEXTURE, clamp(uv - dx, low, high)).a),
			max(texture(TEXTURE, clamp(uv + dy, low, high)).a, texture(TEXTURE, clamp(uv - dy, low, high)).a));
		body += vec4(0.45, 1.0, 0.68, 1.0) * max(0.0, edge - body.a) * (1.0 - body.a);
	}
	COLOR = body * tint;
}
