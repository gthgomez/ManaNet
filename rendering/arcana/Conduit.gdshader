shader_type canvas_item;
render_mode unshaded;
uniform float travel = 0.;
float line(float d, float radius, float blur) {
	return 1. - smoothstep(radius-blur, radius+blur,d);
}
void fragment(){
	float s = UV.x;
	float y = UV.y;
	float d = abs(y);
	float curb = abs(d-16.);
	float joint = abs(mod(s,23.)-11.5);
	float dash = abs(mod(s,33.)-16.5);
	float light = exp(-pow(abs(mod(s-travel,264.)-132.)/53.,2.));
	vec3 c = mix(vec3(.178,.219,.319),vec3(.275,.325,.44),exp(-d*.15));
	c -= .045*smoothstep(10.,14.,d);
	c = mix(c,vec3(.065,.081,.14),smoothstep(13.,15.,d));
	c = mix(c,vec3(.42,.46,.57) + y*.003, line(curb,1.89,.38));
	c += .17*line(abs(d-14.8),.51,.36);
	c -= .19*line(joint,.62,.48)*line(curb,1.92,.55);
	float led = line(joint,mod(s,92.)<23. ? 6.5 : 2.65,.62);
	c += vec3(1.,.64,.24)*led*(.82*line(curb,.54,.41)+.28*exp(-curb*.42));
	float trace = line(dash,8.,.64)*line(d,.63,.55);
	float haze = exp(-d*.29)*line(dash,8.,6.);
	c += vec3(.28,.81,1.)*(trace*(.75+.49*light) + haze*(.22+.24*light));
	float a = line(d,18.,.63);
	float shadow = line(abs(y-3.),21.,5.)*.54;
	COLOR = vec4(mix(vec3(.025,.031,.065),c,a),max(a,shadow))*COLOR;
}
