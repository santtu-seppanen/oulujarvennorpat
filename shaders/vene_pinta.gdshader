shader_type spatial;
// Moottoriveneen pinnat (scripts/muskelivene_malli.gd). Kuvio lasketaan paikasta kappaleen omassa avaruudessa, joten verkko ei
// tarvitse UV:tä. laji: 0 lakattu lasikuitu (vesiraja = 1: tumma levä- ja kalkkiraita vesirajassa), 1 kannen liukuestekuvio,
// 2 keinonahka, 3 venematto, 4 harjattu metalli tai kiillotettu teräs (karheus ratkaisee).
render_mode cull_back;

uniform vec3 vari : source_color = vec3(0.9);
uniform int laji = 0;
uniform float karheus : hint_range(0.0, 1.0) = 0.22;
uniform float hile : hint_range(0.0, 1.0) = 0.0;      // metallihile lakassa
uniform float vesiraja : hint_range(0.0, 1.0) = 0.0;
uniform float metalli : hint_range(0.0, 1.0) = 0.0;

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
	float px = length(fwidth(p));  // pikselin koko metreinä: hienot kuviot häipyvät kaukana
	float iso = kohina(p * 2.3);
	vec3 c = vari;
	float r = karheus;
	float kirkas = 0.0;
	vec3 kallistus = vec3(0.0);
	if (laji == 0) {
		c *= mix(0.97, 1.02, iso);
		r += 0.08 * iso * iso;
		kirkas = 0.75;
		if (hile > 0.0) {
			float h = arpa(floor(p * 520.0)) * (1.0 - smoothstep(0.0012, 0.004, px));
			c = mix(c, c * 1.9 + 0.05, smoothstep(0.86, 1.0, h) * hile);
		}
		float raja = p.y + (kohina(p * vec3(3.0, 1.0, 5.0)) - 0.5) * 0.05;
		float levaa = vesiraja * (1.0 - smoothstep(0.0, 0.085, raja)) * smoothstep(-0.25, 0.0, p.y);
		c = mix(c, vec3(0.20, 0.17, 0.09), levaa * (0.35 + 0.4 * kohina(p * 23.0)));
		r = mix(r, 0.75, levaa);
		kirkas *= 1.0 - levaa;
	} else if (laji == 1) {
		// Vinoneliöt: matalat nystyt vaakapinnalla.
		vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * p.xz * 62.0;
		vec2 f = fract(q) - 0.5;
		float lahi = 1.0 - smoothstep(0.004, 0.012, px);
		float nysty = smoothstep(0.42, 0.2, max(abs(f.x), abs(f.y)));
		vec2 g = f * smoothstep(0.16, 0.32, max(abs(f.x), abs(f.y))) * smoothstep(0.46, 0.38, max(abs(f.x), abs(f.y)));
		vec2 g2 = transpose(mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071))) * g;
		kallistus = vec3(g2.x, 0.0, g2.y) * 1.3 * lahi;
		c *= mix(1.0, mix(0.82, 1.03, nysty), lahi) * mix(0.93, 1.03, iso);
	} else if (laji == 2) {
		float lahi = 1.0 - smoothstep(0.0012, 0.004, px);
		vec3 q = p * 420.0;
		float k0 = kohina(q);
		kallistus = (vec3(kohina(q + vec3(0.6, 0, 0)), kohina(q + vec3(0, 0.6, 0)), kohina(q + vec3(0, 0, 0.6))) - k0) * 0.26 * lahi;
		c *= mix(1.0, mix(0.9, 1.05, k0), lahi) * mix(0.94, 1.04, iso);
		kirkas = 0.15;
	} else if (laji == 3) {
		float lahi = 1.0 - smoothstep(0.002, 0.007, px);
		float nukka = kohina(p * vec3(380.0, 90.0, 380.0));
		c *= mix(1.0, mix(0.6, 1.35, nukka), lahi) * mix(0.85, 1.12, kohina(p * 9.0));
		kallistus = vec3(nukka - 0.5, 0.0, kohina(p.zyx * 380.0) - 0.5) * 0.7 * lahi;
	} else {
		r += 0.1 * (kohina(p * vec3(30.0, 260.0, 30.0)) - 0.5) * (1.0 - smoothstep(0.003, 0.01, px));
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.04, 1.0);
	METALLIC = metalli;
	CLEARCOAT = kirkas;
	CLEARCOAT_ROUGHNESS = 0.08;
	if (dot(kallistus, kallistus) > 0.0) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * kallistus, 0.0)).xyz);
	}
}
