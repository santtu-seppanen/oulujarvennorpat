// Kankaan yhteiset apurit (mpfb_cloth.gdshader ja mpfb_asu.gdshader, perusvaatteet: docs/vaatteet.md).
float kg_h(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float kg_vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(kg_h(i), kg_h(i + vec3(1.0, 0.0, 0.0)), f.x), mix(kg_h(i + vec3(0.0, 1.0, 0.0)), kg_h(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(kg_h(i + vec3(0.0, 0.0, 1.0)), kg_h(i + vec3(1.0, 0.0, 1.0)), f.x), mix(kg_h(i + vec3(0.0, 1.0, 1.0)), kg_h(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// Viiva (puolileveys m), jonka reuna pehmenee kuvapisteen levyiseksi ja häipyy kaukaa.
float kg_viiva(float d, float puoli) {
	float w = max(fwidth(d), 0.0003);
	return (1.0 - smoothstep(puoli, puoli + w, abs(d))) * min(1.0, puoli * 2.0 / w + 0.15);
}

// Tikkaus: katkoviiva etäisyydellä d linjasta, s = matka pitkin linjaa.
float kg_tikki(float d, float s) {
	return kg_viiva(d, 0.0006) * mix(step(0.3, fract(s * 240.0)), 0.7, smoothstep(0.4, 1.2, fwidth(s) * 240.0));
}

// Suorakaide: etäisyys reunasta (sisällä < 0).
float kg_laatikko(vec2 p, vec2 puoli) {
	vec2 e = abs(p) - puoli;
	return length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0);
}

// Kohouma: korkeuskentän h (m) mukainen normaali näkymän avaruudessa (Mikkelsen 2010).
vec3 kg_kohouma(vec3 n, vec3 paikka, float h) {
	vec3 px = dFdx(paikka);
	vec3 py = dFdy(paikka);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - g);
}

// Housujen laskokset (m): lahkeen suussa kengän päällä, polvitaipeessa ja haarassa. Kohina lasketaan paikasta, ei kulmasta: kulma hyppää takana.
float kg_housupoimut(vec3 rp, float suusta, float polvi_y, float haara_y, float taka) {
	float y = rp.y;
	float v = kg_vn(vec3(rp.x * 9.0, y * 9.0, rp.z * 9.0));
	float suu = smoothstep(0.17, 0.03, suusta) * smoothstep(-0.01, 0.035, suusta);
	float polvi = (1.0 - smoothstep(0.02, 0.13, abs(y - polvi_y))) * mix(0.45, 1.0, taka);
	float haara = smoothstep(haara_y - 0.16, haara_y - 0.02, y) * smoothstep(haara_y + 0.09, haara_y, y) * mix(1.0, 0.5, taka);
	float a = kg_vn(vec3(rp.x * 13.0 + v * 2.0, y * 46.0 + v * 5.0, rp.z * 13.0)) - 0.5;
	float b = kg_vn(vec3(rp.x * 10.0, (y + abs(rp.x) * 0.7) * 52.0 + v * 4.0, rp.z * 10.0)) - 0.5;
	return a * 0.0075 * suu + a * 0.0055 * polvi + b * 0.0055 * haara;
}
