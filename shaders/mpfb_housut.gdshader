shader_type spatial;
render_mode cull_disabled;  // lahkeen suusta näkyy kankaan nurja puoli
// MPFB-hahmon farkut tai suorat housut (scripts/vaatteet.gd): saumat, tikkaukset, taskut, vyötärö ja laskokset
// lepoasennon paikasta (CUSTOM0). Tiivistetty Normipäivän mpfb_asu.gdshaderista (ei asuja, repeämiä eikä työhousuja).
#include "res://shaders/kangas.gdshaderinc"
uniform bool farkut = true;
uniform vec4 color : source_color = vec4(0.2, 0.25, 0.4, 1.0);
uniform float rough = 0.88;
uniform vec3 jalka = vec3(0.09, 0.5, 0.0);  // reiden akselin |x|, polven y, akselin z
uniform float vyotaro_y = 1.0;
uniform float haara_y = 0.8;
uniform float suu_uv = 0.0;  // 1 = etäisyys lahkeen suusta on UV2.x (m)
uniform vec3 keskilinja = vec3(0.0);
uniform vec3 tikkaus : source_color = vec3(0.72, 0.5, 0.2);
const float tyo = 0.0;
const float prassi = 0.0;
varying vec3 rp;

float h13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h13(i), h13(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h13(i + vec3(0.0, 1.0, 0.0)), h13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h13(i + vec3(0.0, 0.0, 1.0)), h13(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h13(i + vec3(0.0, 1.0, 1.0)), h13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// Tikkaus: viiva etäisyydellä d (m) keskilinjasta, katkoviivana matkan s (m) mukaan.
float tikki(float d, float s) {
	return (1.0 - smoothstep(0.0007, 0.0014, abs(d))) * step(0.3, fract(s * 240.0));
}

void vertex() {
	rp = CUSTOM0.xyz;
}

void fragment() {
	vec3 c = color.rgb;
	float karheus = rough;
	float suusta = suu_uv > 0.5 ? UV2.x : 1.0;
	float korko = 0.0;
	if (farkut) {
		float s = sign(rp.x);
		vec2 d = vec2(abs(rp.x) - jalka.x, rp.z - jalka.z);
		float kulma = atan(d.x, d.y);  // 0 = eteen, +90° = ulkosivu, 180° = taakse
		float kaari = kulma * 0.075;  // m reiden ympäri (säde n. 7,5 cm)
		bool lahje = rp.y < haara_y;
		float etu = smoothstep(0.25, 0.95, cos(kulma));
		float taka = smoothstep(0.25, 0.95, -cos(kulma));
		// Kivipesu: loimilankojen pystyjuovat, laikut ja kulumat (reiden etupinta, polvet, takamus).
		float juova = vn(vec3(rp.x * 850.0, rp.y * 40.0, rp.z * 850.0));
		juova = mix(juova, 0.5, smoothstep(0.5, 1.5, fwidth(rp.x) * 850.0));
		float laikku = vn(rp * 26.0) * 0.55 + vn(rp * 70.0) * 0.45;
		float reisi = smoothstep(jalka.y + 0.03, jalka.y + 0.16, rp.y) * (1.0 - smoothstep(haara_y - 0.02, haara_y + 0.1, rp.y));
		float polvi = 1.0 - smoothstep(0.02, 0.1, abs(rp.y - jalka.y));
		float istuin = smoothstep(haara_y - 0.01, haara_y + 0.07, rp.y) * (1.0 - smoothstep(haara_y + 0.13, haara_y + 0.22, rp.y));
		float kulunut = max(etu * max(reisi * 0.85, polvi), taka * istuin * 0.75);
		c = color.rgb * mix(1.0, 0.74 + 0.34 * laikku + 0.14 * juova, 0.77);
		c = mix(c, color.rgb * 1.75 + vec3(0.06, 0.07, 0.08), kulunut * (0.3 + 0.35 * laikku) * 0.65);
		// Saumat: ulkosivun ja sisäsivun sauma (tumma uurre, vaaleaksi hankautuneet reunat, ulkosaumassa tikkaus).
		vec3 lanka_c = tikkaus;
		if (lahje || abs(rp.x) > jalka.x) {
			float sd = d.y;  // etäisyys sivutasosta
			float ulko = step(0.0, d.x);
			if (lahje || ulko > 0.5) {
				float uurre = 1.0 - smoothstep(0.0008, 0.002, abs(sd));
				float harja = (1.0 - smoothstep(0.002, 0.006, abs(abs(sd) - 0.005))) * 0.5;
				c = mix(c, c * 1.35 + vec3(0.03), harja);
				c = mix(c, c * 0.45, uurre * 0.8);
				c = mix(c, lanka_c, tikki(sd - 0.006, rp.y) * ulko * 0.9);
			}
		}
		// Lahkeen päärme: taite ja tikkaus, suu kulunut vaaleaksi.
		if (suu_uv > 0.5) {
			float pa = suusta;
			c = mix(c, c * 0.55, (1.0 - smoothstep(0.0008, 0.002, abs(pa - 0.016))) * 0.7);
			c = mix(c, lanka_c, tikki(pa - 0.012, kaari) * 0.9);
			c = mix(c, c * 1.4 + vec3(0.04), (1.0 - smoothstep(0.0, 0.005, pa)) * 0.6);
		}
		// Vyölenkit ja napin paikka vyötärökaitaleessa.
		{
			float vk0 = vyotaro_y - 0.038;
			float lenkki = min(abs(abs(rp.x) - jalka.x * 0.55), abs(abs(rp.x) - jalka.x * 1.75));
			if (rp.y > vk0 - 0.006 && lenkki < 0.006) {
				c = mix(c * 1.12, c * 0.5, smoothstep(0.0042, 0.006, lenkki));
			}
			float nappi = length(vec2(rp.x - 0.012, rp.y - (vk0 + 0.019)));
			if (rp.z > jalka.z && nappi < 0.0085) {
				c = mix(vec3(0.72, 0.6, 0.36), vec3(0.35, 0.28, 0.16), smoothstep(0.005, 0.0085, nappi));
				karheus = 0.35;
			}
		}
		// Vyötärökaitale, etusauma ja sepalus, etutaskut ja takataskut.
		float vk = vyotaro_y - 0.038;
		c = mix(c, c * 0.5, (1.0 - smoothstep(0.0006, 0.0018, abs(rp.y - vk))) * 0.8);
		c = mix(c, lanka_c, tikki(rp.y - vk - 0.004, rp.x + rp.z) * 0.9);
		if (rp.z > jalka.z && rp.y > haara_y + 0.02 && rp.y < vk) {
			c = mix(c, c * 0.45, (1.0 - smoothstep(0.0008, 0.002, abs(rp.x))) * 0.8);
			c = mix(c, lanka_c, tikki(rp.x - 0.024, rp.y) * step(haara_y + 0.075, rp.y) * 0.9);
			// Etutasku: kaari vyötäröltä sivusaumaan.
			vec2 tk = vec2(abs(rp.x) - (jalka.x + 0.075), rp.y - vk);
			float kaari_d = length(tk * vec2(1.0, 0.85)) - 0.085;
			if (tk.x < 0.0 && tk.y < 0.0) {
				c = mix(c, c * 0.5, (1.0 - smoothstep(0.0008, 0.002, abs(kaari_d))) * 0.7);
				c = mix(c, lanka_c, tikki(kaari_d - 0.005, atan(tk.y, tk.x) * 0.085) * 0.9);
			}
		}
		if (rp.z < jalka.z && rp.y > haara_y) {
			// Takatasku: suorakaide, jonka alareuna on kärjellään.
			vec2 tq = vec2(abs(rp.x) - jalka.x * 0.98, rp.y - mix(haara_y, vyotaro_y, 0.56));
			tq.y += max(0.0, 0.02 - abs(tq.x) * 0.33) * step(tq.y, 0.0);
			vec2 e = abs(tq) - vec2(0.064, 0.07);
			float sd2 = length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0);
			c = mix(c, c * 0.55, (1.0 - smoothstep(0.0008, 0.002, abs(sd2))) * 0.7);
			c = mix(c, lanka_c, tikki(sd2 + 0.005, tq.x + tq.y) * 0.9);
			c = mix(c, c * 1.2 + vec3(0.02), (1.0 - smoothstep(0.0, 0.006, abs(sd2 + 0.012))) * 0.3 * step(sd2, 0.0));
		}
		korko = kg_housupoimut(rp, suusta, jalka.y, haara_y, taka);
		karheus = karheus > 0.5 ? 0.86 : karheus;
	} else {
		// Kangashousut: suorat housut (prässi, viistotaskut, takana rakotaskut) tai työhousut (tuplatikkaukset, reisitasku).
		float s = sign(rp.x);
		float kz = rp.y > jalka.y ? mix(keskilinja.y, keskilinja.x, clamp((rp.y - jalka.y) / (haara_y - 0.06 - jalka.y), 0.0, 1.0))
			: mix(keskilinja.y, keskilinja.z, clamp((jalka.y - rp.y) / 0.2, 0.0, 1.0));
		vec2 d = vec2(abs(rp.x) - jalka.x, rp.z - kz);
		float kulma = atan(d.x, d.y);
		float kaari = kulma * 0.075;
		float taka = smoothstep(0.25, 0.95, -cos(kulma));
		bool lahje = rp.y < haara_y;
		float vk = vyotaro_y - 0.038;
		c *= 0.93 + 0.1 * kg_vn(rp * 55.0) + 0.04 * (kg_vn(vec3(rp.x * 700.0, rp.y * 60.0, rp.z * 700.0)) - 0.5) * (1.0 - smoothstep(0.4, 1.2, fwidth(rp.x) * 700.0));
		vec3 lanka = mix(c * 0.6, c * 1.5 + vec3(0.03), step(0.5, tyo));
		// Ulko- ja sisäsauma.
		if (lahje || d.x > 0.0) {
			float sd = d.y;
			c = mix(c, c * 0.5, kg_viiva(sd, 0.0009) * 0.8);
			if (tyo > 0.5 && d.x > 0.0) {
				c = mix(c, lanka, max(kg_tikki(sd - 0.004, rp.y), kg_tikki(sd - 0.011, rp.y)) * 0.8);
			}
		}
		// Prässi edessä ja takana.
		float pe = min(abs(kaari), abs(abs(kulma) - 3.14159) * 0.075);
		float pr = prassi * smoothstep(0.0, 0.05, suusta + 0.05) * smoothstep(haara_y + 0.08, haara_y - 0.05, rp.y);
		korko += 0.0045 * (1.0 - smoothstep(0.0, 0.014, pe)) * pr;
		c = mix(c, c * 1.12, (1.0 - smoothstep(0.0, 0.003, pe)) * pr * 0.6);
		// Lahkeen päärme.
		c = mix(c, tyo > 0.5 ? lanka : c * 0.8, kg_tikki(suusta - 0.026, kaari) * (tyo > 0.5 ? 0.8 : 0.35));
		c = mix(c, c * 0.8, (1.0 - smoothstep(0.0, 0.004, suusta)) * 0.5);
		// Vyötärökaitale, sepalus ja vyölenkit.
		c = mix(c, c * 0.55, kg_viiva(rp.y - vk, 0.0008) * 0.8);
		if (rp.z > jalka.z && rp.y > haara_y + 0.02 && rp.y < vk) {
			c = mix(c, c * 0.5, kg_viiva(rp.x, 0.0010) * 0.8);
			c = mix(c, lanka, kg_tikki(rp.x - 0.026, rp.y) * step(haara_y + 0.07, rp.y) * 0.6);
			// Viistotasku vyötäröltä sivusaumaan.
			vec2 a = vec2(jalka.x - 0.012, vk);
			vec2 b = vec2(jalka.x + 0.06, vk - 0.155);
			vec2 q = vec2(abs(rp.x), rp.y) - a;
			vec2 ab = b - a;
			float t = clamp(dot(q, ab) / dot(ab, ab), 0.0, 1.0);
			float td = length(q - ab * t);
			c = mix(c, c * 0.42, kg_viiva(td, 0.0011));
			c = mix(c, lanka, kg_tikki(td - 0.006, t * 0.17) * 0.6);
		}
		if (rp.z < jalka.z && rp.y > haara_y) {
			vec2 tq = vec2(abs(rp.x) - jalka.x * 0.95, rp.y - mix(haara_y, vyotaro_y, 0.66));
			if (tyo > 0.5) {
				float sd2 = kg_laatikko(tq + vec2(0.0, 0.055), vec2(0.062, 0.068));
				c = mix(c, c * 0.5, kg_viiva(sd2, 0.0009) * 0.8);
				c = mix(c, lanka, kg_tikki(sd2 + 0.004, tq.x + tq.y) * 0.8);
			} else {
				float sd2 = kg_laatikko(tq, vec2(0.058, 0.0035));
				c = mix(c, c * 0.45, kg_viiva(sd2, 0.0009) * 0.9);
				c = mix(c, c * 0.55, kg_viiva(length(tq + vec2(0.0, 0.013)) - 0.003, 0.002) * 0.8);
			}
		}
		korko += kg_housupoimut(rp, suusta, jalka.y, haara_y, taka);
	}
	if (korko != 0.0) {
		NORMAL = kg_kohouma(NORMAL, VERTEX, korko);
	}
	if (!FRONT_FACING) {
		c = color.rgb * 0.6;
	}
	ALBEDO = c;
	ROUGHNESS = karheus;
	SPECULAR = 0.3;
}
