shader_type canvas_item;
render_mode unshaded;
uniform sampler2D setts : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D flags : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 foot;

void vertex() { foot = VERTEX; }

// Distance to a walked line. Negative distances sit within the paved width.
float lane(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p-a, ab) / dot(ab, ab), 0.0, 1.0)) - width;
}
float grain(vec2 p) {
	return texture(earth, p / vec2(761.0, 493.0)).g;
}
void fragment() {
	vec2 p = foot;
	float wear = grain(p);
	float grit = texture(earth, p / vec2(331.0, 216.0)).r;
	float rough_edge = (wear - 0.32) * 97.0 + (grit - 0.32) * 34.0;
	float center = 3065.0 + 36.0 * sin((p.y - 2304.0) / 620.0);
	float spine = abs(p.x - center) - 138.0;
	float across = abs(p.y - (4452.0 + 28.0 * sin(p.x / 595.0))) - 86.0;
	float highway = min(spine, across);
	// An east-west dogleg connects the clothier door and smith doorstep to the cart road.
	float trades = min(lane(p,vec2(2470,3150),vec2(3035,3275),73.0),
		lane(p,vec2(3035,3275),vec2(3635,3344),84.0));
	float west = lane(p,vec2(998,2880),vec2(1008,4520),90.0);
	float east = lane(p,vec2(5220,2795),vec2(5206,4190),80.0);
	float tracks = min(lane(p,vec2(1000,2940),vec2(3040,2990),69.0),
		lane(p,vec2(3090,2870),vec2(5230,2825),71.0));
	float side = min(min(west,east),min(trades,tracks));
	// Fanned work aprons connect to the threshold and thin out towards the rear yards.
	float smith = (length((p-vec2(3620,3260))/vec2(1.62,0.78))-198.0);
	float cloth = (length((p-vec2(2520,3070))/vec2(1.42,0.84))-185.0);
	float square = min(smith,cloth);
	float paved = min(side, square);
	vec3 dirt = texture(earth,p/vec2(818.0,525.0)).rgb;
	vec3 gravel = texture(setts,p/vec2(475.0,310.0)).rgb;
	vec3 stone = texture(flags,p/vec2(535.0,347.0)).rgb;
	vec3 soil = mix(dirt * vec3(1.18,1.10,0.96), gravel, 0.14 + 0.20 * wear);
	// Narrow service paths from the back courts wear down into earth between the setts.
	float smith_yard = lane(p,vec2(3580,3358),vec2(3370,3660),39.0);
	float cloth_yard = lane(p,vec2(2470,3150),vec2(2330,3500),36.0);
	float beaten = 1.0-smoothstep(-15.0,40.0,min(smith_yard,cloth_yard)+rough_edge);
	soil = mix(soil,mix(soil*1.15,gravel,0.37),beaten);
	float verge = 1.0 - smoothstep(-12.0, 54.0, min(paved,highway)+rough_edge);
	vec3 ground = mix(soil, mix(gravel,soil,0.62),verge);
	float lane_fill = 1.0-smoothstep(-22.0,22.0,paved+rough_edge);
	ground = mix(ground, mix(gravel*vec3(1.03,0.97,0.86),soil,0.17+0.18*wear),lane_fill);
	float apron = 1.0-smoothstep(-34.0,18.0,square+rough_edge);
	ground = mix(ground, mix(stone*vec3(1.30,1.16,0.97),gravel,0.22),apron);
	float main_fill = 1.0-smoothstep(-13.0,19.0,highway+rough_edge*0.58);
	float wheel = 1.0-smoothstep(4.0,21.0,abs(abs(p.x-center)-65.0));
	vec3 road = mix(gravel*vec3(1.03,1.00,0.92),stone,0.27+wheel*0.18);
	ground = mix(ground,road,main_fill);
	// Narrow courses of dark edge stones open where the side lanes meet the road.
	float along = spine < across ? p.y : p.x;
	float joint = smoothstep(0.02,0.12,fract(along/39.0 + 0.05*sin(along/71.0)));
	float curb = (1.0-smoothstep(3.0,9.0,abs(highway+12.0+rough_edge*0.22))) * smoothstep(-12.0,22.0,paved);
	ground = mix(ground,mix(stone,gravel,0.32),curb*joint*0.75);
	COLOR=vec4(ground,smoothstep(2236.0,2340.0,p.y));
}
