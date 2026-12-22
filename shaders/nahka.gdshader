shader_type spatial;
// Kiiltävä musta nahka (amatoori_asu.gd: nahkaliivi ja munakuppistringi). Verkon tiedot:
//   UV2 = (etäisyys leikkausreunasta m, matka reunaa pitkin m): reunakäänne ja tikkirivi reunan suuntaisesti,
//   CUSTOM0 = (lepoasennon paikka xyz verkon avaruudessa, osa): rakeisuus ja saumat eivät liu'u liikkeessä.
// Osat: 0 ulkopinta, 1 vuori (sisäpinta), 2 leikattu reuna (paksuus), 3 pussin ulkopinta (keskisauma).
uniform vec4 nahka : source_color = vec4(0.03, 0.028, 0.03, 1.0);
uniform vec4 vuori : source_color = vec4(0.075, 0.045, 0.04, 1.0);
uniform vec4 lanka : source_color = vec4(0.34, 0.32, 0.3, 1.0);
uniform vec4 reuna_vari : source_color = vec4(0.06, 0.04, 0.035, 1.0);
uniform float rough = 0.3;
uniform float kiilto = 0.7;  // clearcoat
uniform float tikki = 0.0065;  // tikkirivi reunasta (m)
uniform float kaanne = 0.0035;  // reunakäänteen leveys (m)
uniform float sivusauma = 0.0;  // 1 = liivin sivu- ja olkasaumat
uniform float side_z = 0.02;  // sivusauma: z = side_z, kun |x| > side_x
uniform float side_x = 0.11;
uniform float olka_y = 1.44;  // olkasauma: z = olka_z, kun y > olka_y
uniform float olka_z = 0.0;
varying vec4 rest;
varying vec2 rn;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Tikkirivi: katkoviiva, kun d (etäisyys rivistä) on lähellä nollaa; u = matka rivin suuntaan.
float stitch(float d, float u) {
	float l = 1.0 - smoothstep(0.0004, 0.00075, abs(d));
	return l * step(0.38, fract(u / 0.0052));
}

// Sauman ura (kaksi nahkaa vastakkain): tumma kapea viiva.
float groove(float d) {
	return 1.0 - smoothstep(0.0003, 0.001, abs(d));
}

void vertex() {
	rest = CUSTOM0;
	rn = UV2;
}

void fragment() {
	int part = int(rest.w + 0.5);
	vec3 c = nahka.rgb;
	float r = rough;
	float cc = kiilto;
	float d = rn.x;
	float grain = vnoise(rest.xyz * 1500.0) * 0.55 + vnoise(rest.xyz * 420.0) * 0.45;
	if (part == 2) {
		// Leikattu reuna: mattapintainen ja hieman ruskeampi (värjätty syrjä).
		c = reuna_vari.rgb;
		r = 0.7;
		cc = 0.1;
	} else if (part == 1) {
		c = vuori.rgb * (0.9 + grain * 0.2);
		r = 0.85;
		cc = 0.0;
		if (d < kaanne) {  // käänne näkyy vuorin puolella
			c = nahka.rgb;
			r = rough;
			cc = kiilto * 0.6;
		}
	} else {
		float fold = 1.0 - smoothstep(kaanne - 0.0007, kaanne, d);
		c *= mix(0.9 + grain * 0.2, 0.75, fold);
		r = mix(r + (grain - 0.5) * 0.14, 0.18, fold);
		float s = stitch(d - tikki, rn.y);
		float g = 0.0;
		if (sivusauma > 0.5) {
			if (abs(rest.x) > side_x && rest.y < olka_y) {
				float dz = rest.z - side_z;
				g = max(g, groove(dz));
				s = max(s, stitch(abs(dz) - 0.0042, rest.y));
			}
			if (rest.y > olka_y) {
				float dz = rest.z - olka_z;
				g = max(g, groove(dz));
				s = max(s, stitch(abs(dz) - 0.0042, rest.x));
			}
		}
		if (part == 3) {  // pussin keskisauma ylhäältä haaraan
			g = max(g, groove(rest.x));
			s = max(s, stitch(abs(rest.x) - 0.0032, rest.y - rest.z));
		}
		c *= 1.0 - 0.6 * g;
		r = mix(r, 0.6, g);
		c = mix(c, lanka.rgb, s);
		r = mix(r, 0.8, s);
		cc *= (1.0 - s) * (1.0 - g);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.05, 1.0);
	SPECULAR = 0.5;
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = 0.16;
}
