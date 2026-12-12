shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);
	// Only the distant mist above the old bridge drifts. The road and figure stay still.
	float distance_to_mist = length((uv - vec2(0.51, 0.44)) / vec2(0.12, 0.08));
	float mist = (1.0 - smoothstep(0.3, 1.0, distance_to_mist)) * smoothstep(0.36, 0.65, base.b);
	vec2 drift = vec2(0.0019 * sin(TIME * 0.26 + uv.y * 8.0), 0.0006 * cos(TIME * 0.21));
	COLOR = vec4(mix(base.rgb, texture(TEXTURE, uv + drift).rgb, mist * 0.42), base.a);
}
