shader_type spatial;
// MPFB-iho (character.gd _mpfb_skin): ihotekstuuri kerrottuna sävyllä ja maltillinen karvoitus. Karvojen tiheys tulee
// ihon UV-avaruuteen paistetusta maskista (mpfb_rig.gd hair_mask: häpykarvat, ohut vana, harva rinta, sääret ja
// kyynärvarret); itse karvat piirretään lyhyinä viivoina UV-soluihin (3 × 3 naapuria), joten ne eivät suttaannu.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.62;
uniform sampler2D hair_mask : hint_default_black, filter_linear;
uniform vec3 hair_color : source_color = vec3(0.2, 0.14, 0.09);
uniform sampler2D tone_fix : hint_default_white, filter_linear;  // jalkaterien sävy nilkan mukaan (Mpfb.foot_tone)
// Sänkiparta (scripts/parta.gd mask): tumma sänki ja lyhyet karvat parran alueelle; beard_amt 0 = ei partaa.
uniform sampler2D beard_mask : hint_default_black, filter_linear;
uniform vec3 beard_color : source_color = vec3(0.12, 0.08, 0.06);
uniform float beard_amt = 0.0;
uniform float hair_amt = 0.0;  // 0 = ei karvoja, 1 = maltillinen (naisilla maski antaa vain häpykarvat)
const float CELLS = 650.0;  // karvasoluja UV-yksikköä kohden (karva ~2 solua)

// Hyllyntä (character.gd _update_jiggle, V-307): siirto verkon avaruudessa, paino CUSTOM1
// (r rinta, g vatsa, b pakara). MPFB:llä vain rinnat (character.gd _mpfb_jiggle_mesh); jalkaterillä ja häpyosalla ei ole
// CUSTOM1:tä, joten paino on 0.
uniform vec3 jiggle_rinta = vec3(0.0);
uniform vec3 jiggle_vatsa = vec3(0.0);
uniform vec3 jiggle_pakara = vec3(0.0);
uniform bool jiggle_debug = false;  // painot väreinä: magenta rinta, syaani vatsa, vihreä pakara
varying vec3 jig_w;
// Suun sisäpinta (ilmeet.gd): CUSTOM3.r = 1 suuontelon pisteissä. Vain r-kanava: OpenGL-piirrolla puuttuvan kanavan alfa on 1.
// Punainen sisäpinta tummennetaan (suuhun ei tule varjoa) ja painetaan 12 mm taaemmas katselusuunnassa, jottei se tule
// ohuen posken tai huulen läpi leveässä hymyssä.
varying float suu_sisa;
const float SUU_TAKSE = 0.012;

void vertex() {
	jig_w = CUSTOM1.rgb;
	VERTEX += jiggle_rinta * CUSTOM1.r + jiggle_vatsa * CUSTOM1.g + jiggle_pakara * CUSTOM1.b;
	suu_sisa = CUSTOM3.r;
	if (suu_sisa > 0.001) {
		mat3 mv = mat3(MODELVIEW_MATRIX);
		vec3 katse = normalize((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		VERTEX += transpose(mv) * katse * (SUU_TAKSE * suu_sisa / dot(mv[0], mv[0]));
	}
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return smoothstep(w, w * 0.35, length(pa - ba * t));
}

// Karvaviivat: solussa karva todennäköisyydellä d; tiheissä (häpy) kiharampi suunta, harvoissa alaspäin kallistuva.
float strands(vec2 uv, float d, float curl) {
	float cell = 1.0 / CELLS;
	vec2 g = floor(uv / cell);
	vec2 f = uv / cell;
	float amt = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 id = g + vec2(float(i), float(j));
			vec2 h = hash2(id);
			if (h.x > d) {
				continue;
			}
			vec2 h2 = hash2(id + 17.3);
			vec2 a = id + h2;
			float ang = mix(-1.9 + (h.y - 0.5) * 0.9, h.y * 6.283, curl);
			float len = mix(1.3, 2.4, h2.y);
			vec2 b = a + vec2(cos(ang), sin(ang)) * len;
			amt = max(amt, seg(f, a, b, 0.2) * mix(0.6, 1.0, h2.x));
		}
	}
	return amt;
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * tint.rgb * texture(tone_fix, UV).rgb;
	ALBEDO = base;
	ROUGHNESS = rough;
	vec4 m = texture(hair_mask, UV);
	// Naisen häpy (maskin b ja a, mpfb_rig.gd): muoto tulee verkosta (luo_hahmot.py make_vulva: ulkohäpyhuulet ja uurre);
	// tässä vain uurteen pohjan varjo, jota pehmeä kokonaisvalo ei anna. b = 0,5 + x / 5,2 cm, a = verho.
	if (m.a > 0.02) {
		float ax = abs(m.b - 0.5) * 0.052;
		float half_w = 0.0012 * smoothstep(0.15, 0.6, m.a);
		float fw = max(fwidth(ax), 0.0002);
		float cleft = (1.0 - smoothstep(half_w - fw, half_w + fw, ax)) * step(0.1, m.a);
		base = mix(base, base * vec3(0.55, 0.42, 0.42), cleft * 0.7);
		ALBEDO = base;
	}
	if (beard_amt > 0.0) {
		float bd = texture(beard_mask, UV).r * beard_amt;
		// Sänki: ihon alla kuultava tumma pohja ja tiheät lyhyet karvat (strands kuten vartalossa, tiheämpi ja kiharaton).
		base = mix(base, base * mix(vec3(1.0), beard_color * 2.2, 0.55), bd);
		float st = strands(UV * 1.6, bd * 0.85, 0.15);
		st = mix(st, bd * 0.3, smoothstep(0.7, 1.6, length(fwidth(UV)) * CELLS * 1.6));  // kaukaa keskisävy
		base = mix(base, beard_color, st * bd * 0.85);
		ALBEDO = base;
	}
	if (hair_amt > 0.0) {
		float d = m.r * hair_amt;
		if (d > 0.01) {
			float curl = m.g;
			float s = strands(UV, d, curl);
			// Kaukaa karvasolu on alle pikselin: viivojen sijaan keskimääräinen sävy (ei pistekohinaa).
			float far = smoothstep(0.7, 1.6, length(fwidth(UV)) * CELLS);
			s = mix(s, d * 0.22, far);
			// Tiheällä alueella ihon pohjasävy tummuu hieman (karvat peittävät ihoa myös piirrettyjen viivojen välissä).
			vec3 under = mix(base, hair_color, 0.28 * d * curl);
			ALBEDO = mix(under, hair_color, s * 0.85);
			ROUGHNESS = mix(rough, 0.8, s);
		}
	}
	if (suu_sisa > 0.001) {
		float ss = smoothstep(0.0, 0.6, suu_sisa);
		ALBEDO = mix(ALBEDO, vec3(0.085, 0.022, 0.022), ss);
		ROUGHNESS = mix(ROUGHNESS, 0.75, ss);
		SPECULAR = mix(0.5, 0.1, ss);
	}
	if (jiggle_debug) {
		ALBEDO = mix(vec3(0.5), vec3(1.0, 0.0, 1.0), jig_w.r) * (1.0 - jig_w.g) + vec3(0.0, 1.0, 1.0) * jig_w.g;
		ALBEDO = mix(ALBEDO, vec3(0.0, 1.0, 0.0), jig_w.b);
	}
}
