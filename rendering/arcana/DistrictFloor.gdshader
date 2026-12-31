shader_type canvas_item;
render_mode unshaded;

// Coordinates are board units even on a letterboxed card. The backdrop fills
// the extra space, but the pier, reactor and gate stay hitched to the route.
uniform vec2 span = vec2(900., 600.);
uniform int district = 0;
uniform vec4 glow : source_color;
uniform vec4 alloy : source_color;
varying vec4 tint;
void vertex() { tint = COLOR; }

float grain(vec2 v) {
	vec3 q = fract(v.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float haze(vec2 p, vec2 r) {
	vec2 v = p / r;
	return exp(-dot(v, v));
}

// Distant facades. A lit return edge and two scales of windows give depth
// even when there are only a few pixels per building in the map picker.
vec3 skyline(vec2 p) {
	float k = floor(p.x / 41.);
	float h = grain(vec2(k, 4.));
	float x = mod(p.x, 41.);
	float y = p.y + 12. + 112. * h;
	vec3 sky = mix(vec3(.026,.049,.107), glow.rgb * .46, smoothstep(-135.,10.,p.y));
	if (y > 0. && x < 39.) {
		float panel = .068 + .16 * h + .082 * step(x, 6.) + .09 * step(y, 2.);
		vec2 grid = vec2(x, y) / vec2(5., 9.);
		float led = step(.57, fract(grid.x)) * step(.68, fract(grid.y));
		led *= step(.64, grain(floor(grid) + k));
		sky = vec3(.024,.04,.085) + glow.rgb * (panel + led * .56);
		sky += vec3(.41,.53,.63) * step(abs(x-7.), .9) * step(.75,h);
	}
	return sky + glow.rgb * .2 * exp(-abs(p.y)*.033);
}

vec3 harbor(vec2 p) {
	if (p.y < 82.) {
		return skyline(p - vec2(0.,82.));
	}
	// Broken ribbons of reflected light between elevated cargo piers.
	float ripples = grain(floor(p * vec2(.055, .59)));
	float chop = grain(floor(p * vec2(.17, 1.)));
	float x = p.x + ripples * 19. + chop * 6.;
	float col = grain(vec2(floor(x / 34.), 3.));
	float band = exp(-.15 * abs(mod(x,34.) - 17.));
	vec3 neon = mix(vec3(.0,.59,.85), vec3(.67,.34,1.), step(.71,col));
	float reflection = (.24 + .76 * col) * (.075 + .25 * ripples + band * chop);
	return vec3(.015,.075,.138) + neon * reflection * exp(-max(p.y-82.,0.)*.0038);
}

vec3 stars(vec2 p) {
	vec2 grid = p / 12.;
	float k = grain(floor(grid));
	vec2 d = fract(grid) - vec2(k, fract(k * 9.));
	float point = step(.89,k) * exp(-dot(d,d)*106.);
	return vec3(.021,.023,.079) + glow.rgb * .19 * haze(p-vec2(370.,140.),vec2(430.,140.))
		+ vec3(.65,.76,.98) * point;
}

// Edge-on accretion disc. Warp the far side into an arc above the event
// horizon, keep the foreground band thin and leave the interior unlit.
vec3 singularity(vec2 p) {
	vec2 v = p - vec2(744.,147.);
	vec2 q = vec2(v.x - .16 * v.y, v.y + .16 * v.x);
	float r = length(q);
	float ring = abs(r - 56.);
	float stream = abs(q.y - 12. * exp(-q.x*q.x*.00014));
	float arc = abs(length(q * vec2(.88,1.)) - 63.);
	float silk = grain(floor(vec2(q.x*.04,stream*1.5)));
	vec3 light = mix(vec3(.32,.54,1.),vec3(1.,.38,.93),smoothstep(-78.,85.,q.x));
	vec3 sky = stars(p) + light * (.76 * exp(-ring*.029) + .46 * exp(-arc*.18));
	sky *= smoothstep(50.,56.,r);
	sky += vec3(.85,.82,1.) * exp(-ring*.66);
	sky += (light + .36) * (.75 + silk*.35) * exp(-stream*.13) * exp(-q.x*q.x*.000047);
	sky += vec3(1.,.86,.78) * exp(-stream*.66) * exp(-q.x*q.x*.000056);
	return sky;
}

vec3 cloudbank(vec2 p) {
	float mist = sin(p.x*.013) * 14. + sin(p.x*.029) * 6.;
	float height = p.y - mist;
	vec3 sky = mix(vec3(.15,.31,.52),vec3(.67,.86,.98),smoothstep(-45.,219.,height));
	return sky + .14 * smoothstep(91.,98.,height) - .11 * smoothstep(134.,142.,height + mist*1.4);
}

// Equipment racks down the sides of wide displays and inside the Undergrid.
vec3 shaft(vec2 p) {
	vec2 g = vec2(p.x/67., p.y/109.);
	vec2 cell = fract(g);
	vec2 d = min(cell,1.-cell);
	float k = grain(floor(g));
	float lip = smoothstep(.02,.06,min(d.x,d.y));
	float vent = step(.18,d.x) * step(.22,d.y);
	float slat = step(.5,fract(p.y/8.));
	vec3 c = alloy.rgb * (.14 + lip*(.32+.22*k) - vent*(.36-.22*slat));
	c += vec3(.073,.086,.13) * step(abs(cell.x-.071),.019);
	c += glow.rgb * step(.62,k) * step(abs(cell.y-.104),.015) * step(.21,d.x);
	return c;
}

// Signed distance from deck edge. Silhouettes are based on the architecture
// of the district, independent of the legal placement bounds.
float deck_edge(vec2 p) {
	float wing = max(abs(p.x-450.) - 240.,0.);
	if (district == 4) {
		float level = p.x < 270. ? 111. : p.x < 365. ? 354. : p.x < 730. ? 174. : 375.;
		if (p.x < 146. && p.y > 211.) {
			return 211. - p.y;
		}
		return p.y - level;
	}
	if (district == 7) {
		float cut = clamp((p.x-277.)*.73,0.,145.);
		return min(p.y - 91. - cut, 477. - p.y);
	}
	if (district == 10) { return min(p.y - 78., p.y + 150. - p.x*.42); }
	if (district == 11) { return p.y - 60. - smoothstep(384.,697.,p.x) * 185.; }
	if (district == 1) { return p.y - 107. - wing * .31; }
	if (district == 5) { return p.y - 81. - min(137.,wing * .86); }
	if (district == 8) { return p.y - 86. - min(155.,max(575.-p.x,0.) * .31); }
	if (district == 9) { return p.y - 88. - min(121.,max(p.x-540.,0.) * .65); }
	return p.y - 58. - min(95.,wing * .45);
}

vec3 metal(vec2 p, float border) {
	vec2 g = p / vec2(60., 40.);
	if (district == 2 || district == 9) {
		g = vec2(p.x + 1.9*p.y, p.x - 1.9*p.y) / 78.;
	} else if (district == 4 || district == 7) {
		g = p / vec2(89., 19.);
	} else if (district == 1 || district == 8) {
		g = p / vec2(32., 64.);
	} else if (district == 10 || district == 11) {
		vec2 q = p - (district == 10 ? vec2(430.,320.) : vec2(450.,300.));
		g = vec2(length(q) / 36., atan(q.y,q.x+.001) * 3.81972);
	}
	vec2 cell = fract(g);
	vec2 line = min(cell, 1.-cell);
	float seam = 1. - smoothstep(.0,.038,min(line.x,line.y));
	float bevel = 1. - smoothstep(.0,.045,min(cell.x,cell.y));
	float k = grain(floor(g));
	float key = .82 + .32 * haze(p-vec2(350.,270.),vec2(385.,310.));
	key += .11*k - .21*seam + .1*bevel + .035*grain(floor(p));
	key -= smoothstep(387.,610.,p.y)*.31 + smoothstep(390.,660.,abs(p.x-450.))*.37;
	vec3 c = alloy.rgb * key;
	c += glow.rgb * (.18 * exp(-border*.019) + .06*haze(p-vec2(680.,320.),vec2(217.,135.)));
	c += glow.rgb * (.43 * step(border,2.3) + .21 * step(abs(border-7.),1.));
	c -= .038 * step(abs(border-11.),1.);
	if (district == 4) {
		c += vec3(.12,.25,.29)*grain(floor(p*vec2(.06,.54)))*exp(-border*.019);
	} else if (district == 6) {
		c *= .38 + .62 * step(.33,grain(floor(g*.5)));
		c += glow.rgb * step(.935,k) * step(cell.y,.047) * .54;
	} else if (district == 8) {
		c -= .04 * step(.57,fract(p.y/5.)) * step(.77,k);
	} else if (district == 9) {
		c += glow.rgb * step(abs(mod(p.x+8.,225.)-112.),1.4)*.25;
	}
	return c;
}

void fragment() {
	vec2 p = (UV-.5)*span + vec2(450.,300.);
	float side = 505. - abs(p.x - 450.);
	float edge = min(side, deck_edge(p));
	vec3 c;
	if (edge >= 0.) {
		c = metal(p,edge);
	} else if (district == 4) {
		c = harbor(p);
	} else if (district == 7) {
		c = cloudbank(p);
	} else if (district == 11) {
		c = singularity(p);
	} else if (district == 10) {
		c = stars(p);
	} else if (district == 8 || side < 0.) {
		c = shaft(p);
	} else {
		c = skyline(vec2(p.x,edge));
	}
	COLOR = vec4(c,1.) * tint;
}
