shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// Kylttilevyn pinta (scripts/kyltit.gd). UV = paikka levyllä metreinä keskeltä (x oikealle, y ylös), UV2.x = 1 levyn pinnassa ja 0 reunassa, UV2.y = 1 takana.
// laji: 0 maalattu pelti, 1 emali, 2 maalattu puu, 3 valomainoksen akryyli, 4 kangas tai pressu, 5 messinki tai pronssi, 6 paperi tai pahvi.

uniform vec3 pohja : source_color = vec3(0.95);
uniform vec3 reuna : source_color = vec3(0.1);
uniform vec2 puoli = vec2(0.5, 0.2);
uniform float pyoristys = 0.03;
uniform float reuna_lev = 0.015;    // reunaviivan leveys (0 = ei reunaa)
uniform float reuna_sis = 0.012;    // viivan etäisyys levyn reunasta
uniform int laji = 0;
uniform float kuluma = 0.35;        // 0 uusi … 1 vanha
uniform float ruuvit = 1.0;         // 0 ei ruuveja, 1 kulmissa, 2 keskilinjalla (tolppakilpi)
uniform float siemen = 0.0;
uniform float hehku = 0.0;          // valomainoksen valo
uniform float paljas = 0.0;         // 1 = takapinta (UV2.y = 1) on paljasta sinkittyä peltiä tai maalaamatonta puuta

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float kohina(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return kohina(p) * 0.55 + kohina(p * 2.3 + 7.1) * 0.3 + kohina(p * 5.1 + 3.7) * 0.15;
}

float laatikko(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV;
	vec2 s = p + siemen * vec2(3.17, 1.73);
	float d = laatikko(p, puoli, pyoristys);          // < 0 levyn sisällä
	float aa = max(fwidth(d), 0.0004);
	vec3 c = pohja;
	float ro = 0.45;
	float me = 0.0;
	float sp = 0.5;
	vec3 kall = vec3(0.0, 0.0, 1.0);                  // pinnan kallistus levyn tasossa
	float hieno = 1.0 - smoothstep(0.002, 0.012, fwidth(p.x)); // yksityiskohdat vain läheltä
	if (reuna_lev > 0.0) {
		float v = smoothstep(-aa, aa, d + reuna_sis + reuna_lev) - smoothstep(-aa, aa, d + reuna_sis);
		c = mix(c, reuna, v);
	}
	float laik = fbm(s * 2.2);
	float valuma = kohina(vec2(s.x * 38.0, s.y * 1.6)) * kohina(vec2(s.x * 11.0, 3.0));
	float ylh = clamp((puoli.y - p.y) / (2.0 * puoli.y), 0.0, 1.0);
	if (laji == 0 || laji == 1) {
		ro = laji == 1 ? 0.14 : 0.42;
		c *= 1.0 - kuluma * 0.10 * laik;                                        // haalistuminen
		c = mix(c, c * vec3(0.70, 0.68, 0.62), kuluma * 0.55 * valuma * (0.4 + 0.6 * ylh)); // sateen valumat
		c = mix(c, vec3(0.42, 0.38, 0.31), kuluma * 0.35 * smoothstep(0.035, 0.0, -d) * fbm(s * 9.0)); // reunaan kertynyt lika
		ro += 0.25 * kuluma * laik;
		if (laji == 1) {                                                        // emali: kupera reuna ja lohkeamat ruosteineen
			float lohk = fbm(s * 26.0) + 0.55 * min(kuluma / 0.35, 1.0) * smoothstep(0.03, 0.0, -d); // siistissä kilvessä reunakin on ehjä
			float ruo = smoothstep(1.02 - 0.22 * kuluma, 1.05 - 0.22 * kuluma, lohk) * hieno;
			c = mix(c, vec3(0.13, 0.065, 0.035), ruo);
			ro = mix(ro, 0.85, ruo);
		}
	} else if (laji == 2) {                                                     // maalattu puu: lautojen saumat, syyt ja hilseily
		float lauta = 0.145;
		float yy = p.y + puoli.y;
		float m = abs(fract(yy / lauta + 0.5) - 0.5) * lauta;
		float sauma = puoli.y > 0.11 ? smoothstep(0.0035, 0.0012, m) : 0.0;
		float syy = kohina(vec2(s.x * 3.0, s.y * 90.0)) * 0.6 + kohina(vec2(s.x * 9.0, s.y * 260.0)) * 0.4 * hieno;
		c *= 0.90 + 0.14 * syy;
		float hils = smoothstep(0.70, 0.78, fbm(vec2(s.x * 6.0, s.y * 30.0)) + 0.25 * kuluma * smoothstep(0.05, 0.0, -d) - 0.20 + 0.22 * kuluma);
		c = mix(c, vec3(0.40, 0.33, 0.26) * (0.7 + 0.5 * syy), hils * kuluma);
		c *= 1.0 - 0.65 * sauma;
		c *= 1.0 - kuluma * 0.12 * laik;
		ro = 0.72;
	} else if (laji == 3) {                                                     // akryyli: putkien valo ja lika
		ro = 0.38;                                                              // opaaliakryyli on puolimattaa: peilikiilto valkaisi kattovalon alla puoli kylttiä
		sp = 0.25;
		c = mix(c, c * vec3(0.78, 0.74, 0.66), kuluma * 0.45 * (0.5 * laik + 0.5 * smoothstep(0.08, 0.0, -d)));
		float putki = 0.82 + 0.18 * cos(p.y / max(puoli.y, 0.05) * 6.2832);
		EMISSION = c * hehku * putki * (0.75 + 0.25 * smoothstep(0.0, 0.10, -d));
	} else if (laji == 4) {                                                     // kangas: loimi, kude ja laskokset
		float kud = hieno * (0.5 + 0.5 * sin(p.x * 2600.0)) * (0.5 + 0.5 * sin(p.y * 2600.0));
		float poimu = fbm(vec2(s.x * 5.0, s.y * 1.6));
		c *= 0.86 + 0.20 * poimu - 0.06 * kud;
		kall.x = (fbm(vec2((s.x + 0.02) * 5.0, s.y * 1.6)) - poimu) * 2.2;
		ro = 0.85;
	} else if (laji == 5) {                                                     // messinki: harjaus ja patina
		float harj = kohina(vec2(s.x * 6.0, s.y * 700.0)) * hieno;
		me = 0.55;                                                              // täysi metalli jäi hämärässä huoneessa mustaksi ja teksti katosi
		ro = 0.30 + 0.18 * harj + 0.25 * kuluma * laik;
		c *= 0.92 + 0.10 * harj;
		c = mix(c, c * vec3(0.45, 0.42, 0.36), kuluma * smoothstep(0.03, 0.0, -d) * 0.8);
	} else {                                                                    // paperi tai pahvi
		ro = 0.92;
		c *= 0.96 + 0.06 * laik;
		c = mix(c, c * vec3(0.95, 0.88, 0.72), kuluma * 0.5 * smoothstep(0.05, 0.0, -d));
		kall.x = (kohina(s * 9.0) - 0.5) * 0.10;
	}
	if (ruuvit > 0.5 && UV2.x > 0.5) {                                          // ruuvinkannat: kupu, ura ja valuma
		float sis = min(0.028, puoli.y * 0.28) + (reuna_lev > 0.0 && reuna_sis < 0.02 ? reuna_lev * 0.5 : 0.0);
		vec2 k = ruuvit > 1.5 ? vec2(puoli.x - sis, 0.0) : puoli - sis;
		vec2 q = ruuvit > 1.5 ? vec2(abs(p.x) - k.x, p.y) : abs(p) - k;
		float r = 0.0065;
		float l = length(q);
		float ra = max(fwidth(l), 0.0003);
		float ru = 1.0 - smoothstep(r - ra, r + ra, l);
		float var = 1.0 - smoothstep(r, r * 1.9, l);
		c *= 1.0 - 0.35 * var * (1.0 - ru);
		float kul = h21(floor(sign(p) * 3.0) + siemen) * 3.14;
		float ura = 1.0 - smoothstep(0.0007, 0.0016, abs(q.x * sin(kul) + q.y * cos(kul)));
		c = mix(c, vec3(0.62, 0.62, 0.60) * (1.0 - 0.7 * ura), ru);
		ro = mix(ro, 0.35, ru);
		me = mix(me, 0.8, ru);
		kall.xy += q / r * 0.6 * ru;
		if (laji < 3) {                                                         // ruostevana ruuvin alla
			float vana = smoothstep(0.006, 0.0, abs(q.x)) * step(q.y * sign(p.y), 0.0) * smoothstep(0.10, 0.0, abs(q.y));
			c = mix(c, vec3(0.45, 0.24, 0.11), vana * kuluma * 0.35 * (1.0 - ru));
		}
	}
	if (paljas > 0.5 && UV2.y > 0.5) {
		if (laji == 2) {
			float syy2 = kohina(vec2(s.x * 3.0, s.y * 90.0));
			c = vec3(0.36, 0.29, 0.21) * (0.80 + 0.30 * syy2) * (1.0 - 0.25 * laik);
			ro = 0.85;
		} else {
			c = vec3(0.50, 0.52, 0.53) * (0.86 + 0.22 * laik) * (1.0 - 0.12 * valuma);
			ro = 0.52;
			me = 0.45;
		}
	}
	if (UV2.x < 0.5) {                                                          // levyn reunapinta
		c = laji == 2 ? c * 0.75 : (laji == 0 ? vec3(0.62, 0.63, 0.64) : c * 0.85);
		me = laji == 0 ? 0.6 : me;
	}
	vec3 t = normalize(TANGENT);
	vec3 b = normalize(BINORMAL);
	NORMAL = normalize(NORMAL + (t * kall.x + b * kall.y) * 0.5);
	ALBEDO = c;
	ROUGHNESS = clamp(ro, 0.05, 1.0);
	METALLIC = me;
	SPECULAR = sp;
}
