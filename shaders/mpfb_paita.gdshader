shader_type spatial;
// MPFB-hahmon t-paita ja pusero (scripts/vaatteet.gd): laskokset, saumat, päärmeet, pääntien resori ja tuulipuvun
// sivuraidat. Kuosi lasketaan lepoasennosta (CUSTOM2/3), koska VERTEX on täällä jo asennon mukainen. Muut vaatteet
// (asut, saappaat) eivät käytä tätä. Tiivistetty Normipäivän mpfb_cloth.gdshaderista selaimen käännösajan takia.
#include "res://shaders/kangas.gdshaderinc"
uniform vec4 color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.96, 0.96, 0.98, 1.0);
uniform float stripes = 0.0;
uniform float triple = 1.0;
uniform float rough = 0.6;
uniform float raita_hiha = 0.0;
uniform float raita_z = 0.0;
uniform vec4 pt = vec4(0.0);  // pyöreä pääntie: etäisyys kaulasta edessä ja takana, z = 2 päällä
uniform vec4 kaulam = vec4(0.0);  // kaulan rengas: juuren y, keskikohdan z, säde sivulle ja eteen
uniform float reuna_alas = 0.0;
uniform int paita = 0;  // 1 = t-paita, 7 = pusero, 0 = pelkkä kangas (verkkahousut)
uniform vec4 pmitat = vec4(0.19, 1.44, 0.9, 0.33);
uniform float etu_z = 0.0;
// Hyllyntä (character.gd _set_jiggle): samat uniformit ja painot (CUSTOM1) kuin iholla.
uniform vec3 jiggle_rinta = vec3(0.0);
uniform vec3 jiggle_vatsa = vec3(0.0);
uniform vec3 jiggle_pakara = vec3(0.0);
varying vec3 lpos;
varying vec3 lnorm;
varying float ulko;

// Raita, jonka keskikohta on center ja puolileveys half_w (m); reuna pehmenee pikselin levyiseksi.
float band(float n, float center, float half_w, float reuna) {
	return 1.0 - smoothstep(half_w - reuna, half_w + reuna, abs(n - center));
}

// Etäisyys kaulan juuresta kankaan pintaa pitkin (likimäärin): x = etäisyys, y = etupuoli (0 takana, 1 edessä), z = korkeus
// juuresta kaulan vieressä (muualla negatiivinen).
vec3 kaulasta(vec3 p) {
	vec2 q = vec2(p.x, p.z - kaulam.y);
	float l = max(length(q), 0.001);
	float ed = 0.5 + 0.5 * q.y / l;
	float sade = kaulam.z * kaulam.w / length(vec2(q.x * kaulam.w, q.y * kaulam.z) / l);
	float h = p.y - kaulam.x + 0.022 * ed;
	return vec3(length(vec2(max(l - sade, 0.0), max(-h, 0.0))), ed, l - sade < 0.03 || ed > 0.7 ? h : -1.0);
}

void vertex() {
	lpos = CUSTOM2.w > 0.5 ? CUSTOM2.xyz : VERTEX;
	lnorm = CUSTOM2.w > 0.5 ? CUSTOM3.xyz : NORMAL;
	ulko = CUSTOM2.w > 0.5 ? CUSTOM3.w : -1.0;
	VERTEX += jiggle_rinta * CUSTOM1.r + jiggle_vatsa * CUSTOM1.g + jiggle_pakara * CUSTOM1.b;
	if (reuna_alas > 0.0) {
		VERTEX -= NORMAL * reuna_alas * (1.0 - smoothstep(0.05, 0.085, kaulasta(lpos).x)) * step(kaulam.x - 0.1, lpos.y);
	}
}

void fragment() {
	float reunasta = 1.0;  // etäisyys pyöreän pääntien reunasta
	if (pt.z > 1.5) {
		vec3 k = kaulasta(lpos);
		reunasta = min(k.x - mix(pt.y, pt.x, k.y), k.z > 0.004 ? -1.0 : 1.0);
		if (reunasta < 0.0) {
			discard;
		}
	}
	vec3 c = color.rgb;
	if (stripes > 0.5) {
		float s = 0.0;
		float z = lpos.z - raita_z;
		if (ulko > 0.3 && (raita_hiha < 0.5 || abs(lpos.x) > 0.085)) {
			float r = clamp(fwidth(z), 0.0006, 0.004);
			s = triple > 0.5 ? max(band(z, 0.0, 0.0055, r), max(band(z, 0.019, 0.0055, r), band(z, -0.019, 0.0055, r))) : band(z, 0.0, 0.015, r);
		}
		c = mix(c, stripe_color.rgb, s);
	}
	float korko = 0.0;
	if (paita > 0) {
		float ax = abs(lpos.x);
		bool hihassa = ax > pmitat.x + 0.02 && true;  // toppatakin leveä helma ei ole hiha
		float helmasta = lpos.y - pmitat.z;
		float hihasta = pmitat.w - ax;
		vec3 tumma = c * 0.6;
		c *= 0.95 + 0.07 * kg_vn(lpos * 60.0);
		// Laskokset: vyötäröllä vaakaan, kainalosta viistosti rinnalle ja kyynärtaipeessa hihan ympäri.
		float vv = kg_vn(lpos * 8.0);
		float vyotaro = smoothstep(0.02, 0.09, helmasta) * smoothstep(0.34, 0.17, helmasta);
		float kainalo = (1.0 - smoothstep(0.03, 0.16, length(vec2(ax - pmitat.x + 0.015, lpos.y - pmitat.y + 0.1))));
		float f1 = kg_vn(vec3(lpos.x * 9.0 + vv * 2.0, lpos.y * 42.0 + vv * 5.0, lpos.z * 9.0)) - 0.5;
		float f2 = kg_vn(vec3((ax + lpos.y) * 40.0 + vv * 4.0, (ax - lpos.y) * 9.0, lpos.z * 7.0)) - 0.5;
		float f3 = kg_vn(vec3(ax * 46.0 + vv * 5.0, lpos.y * 11.0, lpos.z * 11.0)) - 0.5;
		korko = mix(f1 * 0.0065 * vyotaro + f2 * 0.0060 * kainalo, f3 * 0.0065 * smoothstep(0.0, 0.05, hihasta), smoothstep(pmitat.x - 0.01, pmitat.x + 0.05, ax));
		if (!hihassa || paita == 1) {
			// Kädentien ja kyljen saumat.
			c = mix(c, tumma, kg_viiva(ax - pmitat.x - 0.004 + 0.25 * max(0.0, pmitat.y - 0.03 - lpos.y), 0.0008) * step(pmitat.y - 0.115, lpos.y) * 0.7);
		}
		if (!hihassa) {
			c = mix(c, tumma, kg_viiva(lpos.z - etu_z, 0.0008) * step(0.6, abs(lnorm.x)) * step(pmitat.x * 0.5, ax) * step(lpos.y, pmitat.y - 0.1) * 0.6);
		}
		if (paita == 1 || paita == 7) {
			// Helman ja hihansuun päärme.
			c = mix(c, tumma, max(kg_tikki(helmasta - 0.020, lpos.x + lpos.z), kg_tikki(helmasta - 0.0235, lpos.x + lpos.z) * step(float(paita), 1.5)) * (hihassa ? 0.0 : 0.6));
			c = mix(c, tumma, (hihassa ? kg_tikki(hihasta - 0.020, lpos.y + lpos.z) : 0.0) * 0.6);
		}
		if (pt.z > 1.5) {
			// Pääntien resori ja sen sauma.
			float re = reunasta;
			float uurre = mix(0.5 + 0.5 * sin(atan(lpos.x, lpos.z - etu_z) * 260.0), 0.5, smoothstep(0.4, 1.4, fwidth(lpos.x) * 2600.0));
			c = mix(c, c * (0.86 + 0.16 * uurre), 1.0 - smoothstep(0.016, 0.017, re));
			c = mix(c, tumma, kg_viiva(re - 0.0175, 0.0009) * 0.8);
			korko += 0.0012 * (1.0 - smoothstep(0.014, 0.018, re));
		}
	}
	if (korko != 0.0) {
		NORMAL = kg_kohouma(NORMAL, VERTEX, korko);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
