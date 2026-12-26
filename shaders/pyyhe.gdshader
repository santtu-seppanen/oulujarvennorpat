shader_type spatial;
render_mode cull_disabled;
// Froteepyyhe (scripts/pyyhkeet.gd). UV metreinä: x pitkää sivua (0..1,4), y lyhyttä (0..0,7). Kudottu sileä koristenauha ja
// kaksi raitaa molemmissa päissä, päärmeet reunoilla, muualla froteesilmukoiden rakeinen pinta. Vyötärökääreessä sama kangas.
uniform vec3 vari : source_color = vec3(0.8, 0.2, 0.2);
uniform vec3 raita : source_color = vec3(0.95, 0.93, 0.88);
const vec2 KOKO = vec2(1.4, 0.7);

float hajonta(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float kohina(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hajonta(i), hajonta(i + vec2(1.0, 0.0)), f.x), mix(hajonta(i + vec2(0.0, 1.0)), hajonta(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nauha(float x, float a, float b) {
	float e = max(fwidth(x), 0.0008);
	return smoothstep(a - e, a + e, x) * (1.0 - smoothstep(b - e, b + e, x));
}

void fragment() {
	float paa = min(UV.x, KOKO.x - UV.x);  // etäisyys lyhyestä päästä
	float sivu = min(UV.y, KOKO.y - UV.y);
	float dobby = nauha(paa, 0.09, 0.14);
	float r = max(dobby, max(nauha(paa, 0.06, 0.072), nauha(paa, 0.158, 0.17)));
	float paarme = 1.0 - smoothstep(0.012, 0.016, min(paa, sivu));
	vec3 c = mix(vari, raita, r);
	// Silmukat: rakeinen kohina läheltä, kaukaa tasainen sävy.
	float lahi = 1.0 - smoothstep(0.0006, 0.004, max(fwidth(UV.x), fwidth(UV.y)));
	float n = kohina(UV * 420.0) * 0.6 + kohina(UV * 170.0) * 0.4;
	float frotee = (1.0 - max(dobby, paarme)) * lahi;
	c *= mix(1.0, 0.72 + 0.5 * n, frotee);
	c *= mix(1.0, 0.92 + 0.12 * step(0.5, fract(UV.y * 260.0)), dobby * lahi);
	c *= 0.93 + 0.12 * kohina(UV * 9.0);
	ALBEDO = c * mix(1.0, 0.85, paarme);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
	RIM = 0.25;
	RIM_TINT = 0.8;
	BACKLIGHT = c * 0.08;
}
