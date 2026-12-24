shader_type spatial;
render_mode cull_disabled;
// Rakennusten pinnat maailman koordinaateissa (happybeach.gd, world.gd _build_buildings, B.clad_mat/B.seam_mat):
// suomalaisen mökin pystylautavuoraus (peiterimat, laudoittain sävy, syy) ja saumapeltikatto (saumat lappeen
// kaltevuuden suuntaan). Suunta lasketaan pinnan normaalista, joten verkko voi olla mihin suuntaan tahansa
// (pohjapiirroksista tehdyt talot) ja kiertosuunta voi vaihdella (cull_disabled).
// Materiaali: kind >= 0 (yksittäinen laatikko) tai verteksivärin alfa: 0,75 lautavuoraus, 0,55 saumapelti, muu tasainen.
// Väri: verteksiväri (lineaarisena kuten vcol-materiaalissa) kertaa tint.

uniform vec4 tint : source_color = vec4(1.0);
uniform float kind = -1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

const float CLAD = 0.75;
const float SEAM = 0.55;

// Sijainti lasketaan fragmentissa näkymäavaruuden VERTEX:stä (täysi tarkkuus): Compatibility-renderöijän (selain)
// omat varyingit ovat puolitarkkoja, jolloin laudan urat (mm) ja satojen metrien koordinaatit hukkuisivat.

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	highp vec3 rel = mat3(INV_VIEW_MATRIX) * VERTEX;  // kameran suhteen, maailman suunnissa
	highp vec3 wp = rel + CAMERA_POSITION_WORLD;
	float id = kind >= 0.0 ? kind : COLOR.a;
	vec3 c = COLOR.rgb * tint.rgb;
	float rough = 0.85;
	float spec = 0.4;
	float metal = 0.0;
	// Pinnan normaali verkosta (litteät normaalit: world.gd ja laatikot); derivaatoista laskettu kohisisi, ja pienikin
	// suuntavirhe kertautuu satojen metrien koordinaateissa.
	// Kiertosuunta vaihtelee (pohjapiirrokset): normaali käännetään katsojaa kohti, ettei pinta valaistu väärältä puolelta.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	highp vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	// Vaakasuunta pinnalla (seinän leveys, lappeen räystäslinja); vaakapinnoilla x.
	vec2 h = wn.xz;
	highp vec2 t = length(h) > 0.15 ? normalize(vec2(-h.y, h.x)) : vec2(1.0, 0.0);
	highp float u = dot(wp.xz, t);
	// Pikselin koko pinnalla: kuvio häivytetään kaukana, ettei se välky (Compatibility-renderöijässä ei TAA:ta).
	float fw = max(fwidth(u), 1e-4);
	if (abs(id - CLAD) < 0.04) {
		// Lauta 0,14 m ja sen päällä kapea peiterima: rima vaaleampi, sen reunoilla varjo.
		float w = 0.14;
		highp float f = fract(u / w);
		float board = floor(u / w);
		float fade = 1.0 - smoothstep(0.02, 0.08, fw);
		float batten = smoothstep(0.0, 0.03, f) * smoothstep(0.24, 0.21, f);
		float shadow = smoothstep(0.24, 0.34, f) * 0.4 + 0.6;
		float edge = smoothstep(0.0, 0.03, f);
		float k = mix(1.0, mix(shadow, 1.15, batten) * mix(0.3, 1.0, edge), fade);
		k *= mix(1.0, 0.9 + 0.18 * hash11(board), fade);
		k *= 0.93 + 0.12 * texture(noise_tex, vec2(board * 0.37 + u * 0.05, wp.y * 0.04)).r;
		c *= k;
		rough = 0.9;
		spec = 0.3;
	} else if (abs(id - SEAM) < 0.04) {
		// Saumapelti: 0,5 m kaistat, sauma kirkas viiva ja sen vieressä varjo, kaistan keskellä aaltoilu.
		float w = 0.5;
		highp float f = fract(u / w);
		float fade = 1.0 - smoothstep(0.03, 0.12, fw);
		float seam = 1.0 - smoothstep(0.0, 0.025, min(f, 1.0 - f));
		float shade = smoothstep(0.0, 0.08, f);
		float k = mix(1.0, mix(0.7, 1.0, shade) + seam * 0.5, fade);
		k *= 0.95 + 0.08 * texture(noise_tex, wp.xz * 0.15 + vec2(wp.y * 0.1)).r;
		c *= k;
		rough = 0.45;
		spec = 0.55;
		metal = 0.35;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
}
