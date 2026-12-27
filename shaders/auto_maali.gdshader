shader_type spatial;
// Auton maalipinta (scripts/auto_osat.gd maali): lakattu maali, helmoihin roiskunut kura, pöly vaakapinnoilla ja vanhoissa autoissa
// ruoste helmoissa ja pyörien ympärillä. Paikka lasketaan auton koordinaateista (yhdistetyssä verkossa VERTEX on auton koordinaatti,
// y = 0 maassa), joten kori ei tarvitse UV:tä. Sama varjostin likaa puskurit ja listat (lakka = 0, auto_osat.gd likaiset) sekä
// pyörät (pyora = 1: lika kertyy vanteen syvennyksiin ja reunaan, paikka pyörän omista koordinaateista, akseli x).
render_mode cull_back;

uniform vec3 vari : source_color = vec3(0.6);
uniform float lika : hint_range(0.0, 1.0) = 0.4;
uniform float ruoste : hint_range(0.0, 1.0) = 0.0;
uniform float kulunut : hint_range(0.0, 1.0) = 0.0;  // haalistunut maali: lakka himmeä ja väri vaaleampi
uniform vec2 akselit = vec2(-1.25, 1.25);  // akselien z
uniform float sade = 0.30;  // pyörän säde (pyora = 1: vanteen säde)
uniform float lakka = 1.0;  // 0 = muovi, kumi tai kromi: ei lakkaa
uniform float metalli = 0.22;
uniform float karheus = 0.30;
uniform float pyora = 0.0;
uniform float puolilev = 0.09;  // pyörän leveyden puolikas (pyora = 1)

varying vec3 paikka;
varying vec3 suunta;

float arpa(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float kohina(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(arpa(i), arpa(i + vec3(1, 0, 0)), f.x), mix(arpa(i + vec3(0, 1, 0)), arpa(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(arpa(i + vec3(0, 0, 1)), arpa(i + vec3(1, 0, 1)), f.x), mix(arpa(i + vec3(0, 1, 1)), arpa(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	paikka = VERTEX;
	suunta = NORMAL;
}

void fragment() {
	vec3 p = paikka;
	float iso = kohina(p * 3.1);
	float keski = kohina(p * vec3(11.0, 9.0, 11.0) + 7.0);
	float pieni = kohina(p * 47.0 + 3.0);
	float kaukana = clamp(length(fwidth(p)) * 26.0, 0.0, 1.0);
	pieni = mix(pieni, 0.5, kaukana);
	// Etäisyys lähimmästä pyörästä: pyörä heittää kuraa taakseen ja kaaren ympärille.
	float dz1 = p.z - akselit.x;
	float dz2 = p.z - akselit.y;
	float r1 = length(vec2(dz1, p.y - sade));
	float r2 = length(vec2(dz2, p.y - sade));
	float kaari = 1.0 - smoothstep(sade * 1.25, sade * 2.1, min(r1, r2));
	float perassa = max(smoothstep(0.0, 0.2, dz1) * (1.0 - smoothstep(0.35, 1.0, dz1)), smoothstep(0.0, 0.2, dz2) * (1.0 - smoothstep(0.35, 1.0, dz2)));
	// Kura: tihein helmassa, ohenee ylöspäin; yläraja aaltoilee.
	float raja = 0.40 + 0.16 * iso + 0.16 * perassa + 0.08 * kaari;
	float kura = 1.0 - smoothstep(raja * 0.45, raja * 1.45, p.y + (keski - 0.5) * 0.10);
	kura = clamp(kura * (0.55 + 0.75 * pieni * keski * 1.7) + 0.35 * kaari * keski, 0.0, 1.0);
	float roiske = smoothstep(0.80, 0.90, pieni) * (1.0 - smoothstep(0.35, 0.95, p.y)) * (0.4 + perassa);
	kura = clamp((kura + roiske * 0.5) * lika * 1.15, 0.0, 0.94) * (1.0 - smoothstep(0.55, 0.95, suunta.y) * 0.6);
	// Pöly: vaakapinnoilla ohut kerros, sateen valumat jättävät laikkuja.
	float poly = smoothstep(0.35, 0.95, suunta.y) * (0.30 + 0.55 * iso * keski * 1.6) * lika * 0.24 + 0.04 * lika * iso;
	vec3 maali = mix(vari, mix(vari, vec3(dot(vari, vec3(0.33)) * 1.15 + 0.04), 0.5), kulunut * (0.35 + 0.65 * smoothstep(0.2, 0.9, suunta.y)) * 0.6);
	// Ruoste: laikut helmassa ja kaarien reunoissa, ympärillä kuplinut maali.
	float alttius = (1.0 - smoothstep(0.26, 0.52, p.y)) * 0.9 + (1.0 - smoothstep(sade * 1.18, sade * 1.42, min(r1, r2))) * 0.9;
	float rn = kohina(p * vec3(19.0, 24.0, 19.0) + 21.0) * 0.62 + keski * 0.3 + (pieni - 0.5) * 0.22;
	float rl = smoothstep(1.13 - ruoste * 0.62, 1.17 - ruoste * 0.62, rn + alttius * 0.44);
	float kupla = smoothstep(1.03 - ruoste * 0.62, 1.12 - ruoste * 0.62, rn + alttius * 0.44) * (1.0 - rl);
	rl *= step(0.001, ruoste);
	kupla *= step(0.001, ruoste);
	if (pyora > 0.5) {
		// Jarrupöly ja kura: syvennykset ja vanteen reuna tummimmat, renkaan kyljessä ohut pölykerros.
		float r = length(p.yz) / sade;
		float syva = smoothstep(0.0, 0.045, puolilev - abs(p.x));
		float vanteessa = 1.0 - smoothstep(0.98, 1.04, r);
		float reuna = smoothstep(0.62, 1.0, r);
		kura = lika * mix(0.30 + 0.35 * keski, 0.16 + (0.55 * syva + 0.30 * reuna) * (0.45 + 0.9 * keski) + 0.12 * iso, vanteessa);
		kura = clamp(kura + lika * 0.35 * smoothstep(0.78, 0.9, pieni) * vanteessa, 0.0, 0.85);
		poly = 0.0;
	}
	vec3 rv = mix(vec3(0.115, 0.038, 0.016), vec3(0.30, 0.105, 0.032), pieni);
	vec3 kv = mix(vec3(0.105, 0.08, 0.055), vec3(0.225, 0.185, 0.135), pieni * 0.6 + iso * 0.4);
	vec3 c = mix(mix(maali, maali * vec3(0.72, 0.52, 0.36), kupla * 0.6), rv, rl);
	c = mix(c, vec3(0.44, 0.40, 0.33), clamp(poly, 0.0, 0.6));
	ALBEDO = mix(c, kv, kura);
	float peitto = clamp(max(max(kura, rl), poly * 1.2), 0.0, 1.0);
	METALLIC = metalli * (1.0 - peitto);
	ROUGHNESS = mix(mix(karheus, max(karheus, 0.52), kulunut), 0.92, peitto);
	SPECULAR = mix(0.5, 0.2, peitto);
	CLEARCOAT = lakka * mix(0.9, 0.25, kulunut) * (1.0 - peitto);
	CLEARCOAT_ROUGHNESS = mix(0.06, 0.3, kulunut);
}
