shader_type spatial;
// Auton ikkunalasi (scripts/auto_osat.gd lasi): kohtisuoraan katsottuna sisusta näkyy, viistosta lasi heijastaa taivasta.
// Lasi on kaksi pintaa (ulko- ja sisäpinta): sisäpinta on ohut, jotta tummuus ei kertaannu.
// lika: ohut pölykalvo ja sateen valumat; perässä eniten. Tuulilasissa (UV2 = paikka pyyhinten juuresta, y + 1, ks. auto_lasit.gd
// pyyhkimet) kalvo on vain pyyhkäisykaarten ulkopuolella, ja kaarten reunaan jää likaraita.
render_mode blend_mix, cull_disabled, depth_draw_opaque;

uniform vec3 savy : source_color = vec3(0.09, 0.12, 0.12);
uniform float peitto = 0.36;
uniform float lika : hint_range(0.0, 1.0) = 0.0;
uniform vec4 pyyhin = vec4(-0.61, -0.01, 0.10, 0.52);  // nivelten x, sulan sisä- ja ulkosäde (m)

varying vec3 paikka;
varying vec3 suunta;

float arpa(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float kohina(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(arpa(i), arpa(i + vec2(1, 0)), f.x), mix(arpa(i + vec2(0, 1)), arpa(i + vec2(1, 1)), f.x), f.y);
}

// Pyyhkäisyn sektori nivelestä n: etäisyys reunasta metreinä, negatiivinen = pyyhitty.
float sektori(vec2 q, float n) {
	vec2 d = q - vec2(n, 0.0);
	float r = length(d);
	float saateessa = max(r - pyyhin.w, pyyhin.z - r);
	// Sulka kulkee vaakatasosta (4 astetta) hieman pystyn yli (104 astetta).
	float ala = dot(d, vec2(sin(0.07), -cos(0.07)));
	float yla = dot(d, vec2(-cos(0.245), -sin(0.245)));
	return max(saateessa, max(ala, yla));
}

void vertex() {
	paikka = VERTEX;
	suunta = NORMAL;
}

void fragment() {
	float nv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float f = pow(1.0 - nv, 3.0);
	float d = 0.0;
	if (lika > 0.0 && FRONT_FACING) {  // kalvo kerran, vaikka lasissa on kaksi pintaa
		bool sivu = abs(suunta.x) > 0.6;
		vec2 q = sivu ? paikka.zy : paikka.xy;
		float laikku = kohina(q * 5.0) * 0.6 + kohina(q * 19.0) * 0.4;
		float valuma = kohina(vec2(q.x * 46.0, q.y * 2.2)) * kohina(vec2(q.x * 13.0, q.y * 1.1 + 5.0));
		float takana = sivu || UV2.y > 0.5 ? 0.0 : smoothstep(0.2, 0.6, suunta.z);
		d = lika * (0.10 + 0.24 * laikku + 0.42 * valuma) * (1.0 + 0.7 * takana);
		if (UV2.y < 0.5 && !sivu && suunta.z < -0.3) {
			d *= 0.4;  // rekan ja bussin tuulilasi: pyyhitty, mutta kaaria ei lasketa
		}
		if (UV2.y > 0.5) {
			vec2 t = vec2(UV2.x, UV2.y - 1.0);
			float e = min(sektori(t, pyyhin.x), sektori(t, pyyhin.y));
			float leveys = max(fwidth(e), 0.002);
			float puhdas = 1.0 - smoothstep(-leveys, leveys, e + (kohina(t * 60.0) - 0.5) * 0.008);
			float raita = (1.0 - smoothstep(0.004, 0.022, abs(e - 0.006))) * (0.5 + 0.5 * laikku);
			d = mix(d * 1.35, d * 0.16, puhdas) + lika * 0.26 * raita * (1.0 - puhdas);
		}
		d = clamp(d, 0.0, 0.62);
	}
	float a = FRONT_FACING ? mix(peitto, 0.93, f) : 0.1;
	float yht = 1.0 - (1.0 - a) * (1.0 - d);
	// Kalvon osuus pinnan väristä: pöly on kalvon päällä.
	float osa = clamp(d / max(yht, 0.001), 0.0, 1.0);
	ALBEDO = mix(savy, vec3(0.42, 0.385, 0.32), osa);
	METALLIC = 0.0;
	SPECULAR = mix(0.9, 0.25, osa);
	ROUGHNESS = mix(0.03, 0.85, osa);
	ALPHA = yht;
}
