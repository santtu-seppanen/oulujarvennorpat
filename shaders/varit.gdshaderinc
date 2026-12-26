// Yhteensopiva piirto (selain) laskee valon ja värit sRGB-avaruudessa: source_color-tekstuurit ja -värit tulevat sellaisinaan
// eikä lopputulosta muunneta. Lineaarisina kirjoitetut vakiot ja laskut muunnetaan siksi: LIN sisään, ULOS ulos.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define LIN(c) pow(c, vec3(2.2))
#define ULOS(c) pow(max(c, vec3(0.0)), vec3(0.4545))
#else
#define LIN(c) (c)
#define ULOS(c) (c)
#endif
