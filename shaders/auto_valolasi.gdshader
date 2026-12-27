shader_type spatial;
// Vilkun, takavalon ja peruutusvalon värillinen muovilasi (scripts/auto_osat.gd valolasi): pieni prismakuvio, vaakaurat ja kiiltävä pinta.
// Kuvio lasketaan auton koordinaateista (yhdistetyssä verkossa VERTEX on auton koordinaatti), joten osille ei tarvita UV:tä.
render_mode cull_back;

uniform vec3 vari : source_color = vec3(0.7, 0.02, 0.04);
uniform float hehku = 0.04;
uniform float ruutu = 0.0075;

varying vec3 paikka;
varying vec3 suunta;

void vertex() {
	paikka = VERTEX;
	suunta = NORMAL;
}

void fragment() {
	vec3 a = abs(suunta);
	vec2 p = a.x > a.z && a.x > a.y ? paikka.zy : (a.z >= a.y ? paikka.xy : paikka.xz);
	vec2 s = p / ruutu;
	float lahella = 1.0 - clamp(max(fwidth(s.x), fwidth(s.y)) * 1.6, 0.0, 1.0);
	vec2 f = fract(s) - 0.5;
	// Pieni pyramidi joka ruudussa: normaali kallistuu ruudun reunoja kohti.
	vec2 g = abs(f.x) > abs(f.y) ? vec2(sign(f.x), 0.0) : vec2(0.0, sign(f.y));
	vec3 tx = dFdx(VERTEX);
	vec3 ty = dFdy(VERTEX);
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	float det = px.x * py.y - px.y * py.x;
	vec3 t = (tx * py.y - ty * px.y) / (abs(det) < 1e-12 ? 1e-12 : det);
	vec3 b = (ty * px.x - tx * py.x) / (abs(det) < 1e-12 ? 1e-12 : det);
	vec3 n0 = NORMAL;
	NORMAL = normalize(n0 - (normalize(t) * g.x + normalize(b) * g.y) * 0.24 * lahella);
	float reuna = smoothstep(0.38, 0.5, max(abs(f.x), abs(f.y)));
	float keski = 1.0 - smoothstep(0.0, 0.5, length(f));
	float kuvio = mix(1.0, 0.84 + 0.3 * keski - 0.16 * reuna, lahella);
	float nv = clamp(dot(n0, VIEW), 0.0, 1.0);
	ALBEDO = vari * kuvio * mix(0.75, 1.0, nv);
	EMISSION = vari * hehku * kuvio;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	CLEARCOAT = 0.9;
	CLEARCOAT_ROUGHNESS = 0.05;
}
