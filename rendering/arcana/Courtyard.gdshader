shader_type canvas_item;
render_mode unshaded;
// Reuse the painted skyline, wall signs and foreground roofs from reference C.
// The floor underneath the playable area is generated here. Its light direction
// and orthographic projection match the turntables in tools/arcana/foundry.py.
float noise_cell(vec2 id) {
	vec3 n = fract(id.xyx * vec3(.1031, .1030, .0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}
float spot(vec2 p, vec2 center, vec2 radius) {
	vec2 d = (p - center) / radius;
	return exp(-dot(d,d));
}
varying vec4 tint;
void vertex() { tint = COLOR; }

void fragment(){
	vec2 p = UV * vec2(1672.,941.);
	float x = p.x;
	float y = p.y;
	vec2 g = vec2(x * .021 + y * .043, x * .021 - y * .043);
	vec2 cell = fract(g);
	float tile = noise_cell(floor(g));
	vec2 edge = min(cell, 1.-cell);
	float seam = 1.-smoothstep(0., .04, min(edge.x, edge.y));
	float bevel = 1.-smoothstep(.0, .04, min(cell.x, 1.-cell.y));
	float light = .67 + .33 * spot(p, vec2(830,420),vec2(750,510));
	light -= .18 * smoothstep(640.,830.,y);
	light += .075 * tile - .1 * seam + .061 * bevel + .03 * noise_cell(floor(p));
	vec3 slate = vec3(.238,.277,.371) * light;
	slate += vec3(.100,.052,.018)*spot(p,vec2(390,396),vec2(498,200));
	slate += vec3(.0,.048,.099)*spot(p,vec2(1440,350),vec2(384,275));
	slate += vec3(.0,.025,.05)*spot(p,vec2(660,670),vec2(420,208));
	// A feathered silhouette passes below the signs and above all actors.
	float left = min(356., 367. - .365 * x);
	float right = min(328., 203. + .36*(x-1300.));
	float skyline = max(left, right);
	skyline = max(skyline, 182. - 44.*smoothstep(536.,622.,x));
	skyline = max(skyline, 164. - .11*abs(x-875.));
	skyline = max(skyline, 248.-.58*abs(x-987.));
	skyline = max(skyline, 321.-.55*abs(x-465.));
	skyline = max(skyline, 414.-.44*abs(x-188.));
	skyline = max(skyline, 411.-.74*abs(x-1485.));
	skyline = min(skyline, 338. + 2.*max(0.,x-80.));
	skyline = min(skyline, 342. + 2.*max(0.,1582.-x));
	float wall = 1. - smoothstep(skyline-10.,skyline+16.,y);
	float roof = min(600.+abs(x-172.)*.52, 554.+(1672.-x)*.71);
	roof = min(roof, 735.+abs(x-1250.)*.32);
	roof = min(roof, 704.+abs(x-460.)*.44);
	float front = smoothstep(roof-21.,roof+5.,y);
	// No HUD, markers, road, units or selection panel from the painting.
	float mask = max(wall,front)*smoothstep(70.,78.,y)*(1.-smoothstep(777.,788.,y));
	vec3 art = texture(TEXTURE,UV).rgb;
	COLOR = vec4(mix(slate, art, mask), 1.)*tint;
}
