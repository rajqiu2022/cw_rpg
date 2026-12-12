shader_type canvas_item;
render_mode unshaded;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 span = TEXTURE_PIXEL_SIZE * vec2(4.0, 7.0);
	float brush = texture(TEXTURE, UV).a;
	float edge = max(
		max(texture(TEXTURE, UV + vec2(span.x, 0.0)).a, texture(TEXTURE, UV - vec2(span.x, 0.0)).a),
		max(texture(TEXTURE, UV + vec2(0.0, span.y)).a, texture(TEXTURE, UV - vec2(0.0, span.y)).a)
	);
	float gold = smoothstep(0.04, 0.46, brush);
	float shadow = smoothstep(0.06, 0.6, edge);
	vec3 shaded_gold = tint.rgb * vec3(0.86, 0.75, 0.68);
	COLOR = vec4(mix(vec3(0.13, 0.058, 0.016), shaded_gold, gold), max(gold, shadow * 0.9) * tint.a);
}
