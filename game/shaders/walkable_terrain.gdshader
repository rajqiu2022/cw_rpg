shader_type canvas_item;
uniform sampler2D path_mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D vegetation : source_color, repeat_enable, filter_linear_mipmap;
uniform bool underground = false;
uniform bool cave_edge_fade = false;
uniform vec2 terrain_texture_scale = vec2(1.0);

void fragment() {
	vec2 uv = UV;
	vec3 coarse = texture(rock, fract(uv * vec2(3.7, 2.5) * terrain_texture_scale)).rgb;
	vec3 fine = texture(soil, fract(uv * vec2(4.8, 3.2) * terrain_texture_scale)).rgb;
	vec3 leaves = texture(vegetation, fract(uv * vec2(5.2, 3.6))).rgb;
	float grain = dot(coarse, vec3(.30,.51,.19));
	vec2 shift = (coarse.rg - .38) * .012;
	float route = textureLod(path_mask, uv + shift, 2.15).r;
	if (underground) {
		float chamber = smoothstep(.04,.91,route);
		float bounce = clamp(.83 - distance(uv, vec2(.51,.41))*.52,.48,.83);
		vec3 slate = mix(coarse*.48, fine*.38 + coarse*.42, chamber);
		vec3 cave_floor = slate * mix(vec3(.39,.43,.46),vec3(.79,.87,.93)*bounce,chamber)
				+ vec3(.011,.013,.016);
		if (cave_edge_fade) {
			vec2 edge = min(uv, 1.0 - uv);
			float interior = smoothstep(0.015, 0.115, min(edge.x * 1.5, edge.y));
			cave_floor = mix(vec3(.029,.023,.018), cave_floor, interior);
		}
		COLOR = vec4(cave_floor,1.);
	} else {
		float verge = smoothstep(.10,.83,route + (grain-.36)*.39);
		COLOR = vec4(mix(leaves*vec3(.73,.78,.64),
				mix(fine,coarse,.22)*vec3(1.07,1.00,.86),verge),1.);
	}
}
