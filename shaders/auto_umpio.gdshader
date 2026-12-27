shader_type spatial;
// Auton umpiovalo (scripts/auto_osat.gd umpio): lasin takana näkyy syvä heijastinkuppi, polttimo ja lasin pystyurat, vaikka verkko
// on vain kupera lasi. UV = piste lasin keskeltä metreinä, UV2 = lasin puolikoko (y < 0: pyöreä valo). Säde kulkee lasista kuppiin
// ja kupin normaali annetaan valaistukselle, joten taivas, aurinko ja muut valot heijastuvat kupista oikein.
render_mode cull_back;

uniform float syvyys = 0.075;
uniform float ura = 95.0;  // lasin pystyurien tiheys (rad/m * pi)
uniform float hehku = 0.35;

float ruutu(float x, float v) {
	return smoothstep(1.0 - v, 1.0, abs(fract(x) * 2.0 - 1.0));
}

void fragment() {
	vec2 h = abs(UV2);
	bool pyorea = UV2.y < 0.0;
	vec2 p = UV;
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.12));
	float kaukana = clamp(fwidth(p.x) * 220.0, 0.0, 1.0);  // urat häviävät, kun ne ovat pikseliä kapeampia
	// Lasin urat taittavat sädettä sivuun.
	float u = p.x * ura;
	vec2 d = -v.xy / v.z;
	d.x += sin(u * 6.2832) * 0.35 * (1.0 - kaukana);
	float r2 = h.x * h.x * 1.05;
	vec3 n = vec3(0.0, 0.0, 1.0);
	vec2 q = p;
	bool seina = false;
	const int ASKELIA = 12;
	for (int i = 1; i <= ASKELIA; i++) {
		float t = syvyys * float(i) / float(ASKELIA);
		q = p + d * t;
		if (!pyorea && (abs(q.y) > h.y || abs(q.x) > h.x)) {
			seina = true;
			n = abs(q.y) > h.y ? vec3(0.0, -sign(q.y), 0.25) : vec3(-sign(q.x), 0.0, 0.25);
			break;
		}
		if (t >= syvyys * (1.0 - dot(q, q) / r2)) {
			break;
		}
	}
	float k = 2.0 * syvyys / r2;
	if (!seina) {
		n = vec3(-q.x * k, -q.y * k, 1.0);
	}
	n = normalize(n);
	// Kupin varjostus: pohja ja seinien juuri ovat tummempia kuin kupin reuna, joten syvyys erottuu.
	float syva = seina ? clamp(1.0 - abs(abs(q.y) - h.y) * 20.0, 0.0, 1.0) : 1.0;
	float varjo = mix(0.42, 1.0, smoothstep(0.0, 0.9, dot(q / h, q / h) * 0.5)) * (pyorea ? 1.0 : mix(0.55, 1.0, smoothstep(0.0, 0.22, 1.0 - abs(q.y) / h.y)));
	varjo *= seina ? 0.6 * syva : 1.0;
	// Polttimo kupin keskellä ja sen kromattu suojus.
	vec2 b = p + d * syvyys * 0.55;
	float lamppu = 1.0 - smoothstep(0.013, 0.017, length(b));
	float ydin = 1.0 - smoothstep(0.004, 0.012, length(b));
	// Lasin reuna: tumma tiiviste.
	float reuna = pyorea ? h.x - length(p) : min(h.x - abs(p.x), h.y - abs(p.y));
	float tiiviste = 1.0 - smoothstep(0.003, 0.0055, reuna);
	float raita = ruutu(u, 0.28) * (1.0 - kaukana);
	float vaaka = (1.0 - smoothstep(0.0008, 0.002, abs(p.y - h.y * 0.35))) * (1.0 - kaukana);
	NORMAL = normalize(mix(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z, NORMAL, tiiviste));
	vec3 kuppi = vec3(0.93, 0.94, 0.95) * (seina ? 0.8 : 1.0);
	ALBEDO = mix(mix(kuppi * varjo * (1.0 - 0.16 * raita - 0.18 * vaaka), vec3(0.85, 0.83, 0.76), lamppu), vec3(0.03), tiiviste);
	METALLIC = 0.82 * (1.0 - tiiviste) * (1.0 - lamppu);
	ROUGHNESS = mix(0.3, 0.8, tiiviste);
	SPECULAR = 0.5;
	CLEARCOAT = 1.0 - tiiviste;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = vec3(1.0, 0.95, 0.82) * hehku * (ydin + 0.12 * lamppu) * (1.0 - tiiviste);
}
