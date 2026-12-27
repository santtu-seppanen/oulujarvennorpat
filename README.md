# Oulujärven norpat

3D-peli Oulujärven rannalla Äpätissä (Vaala). Maailma on tehty oikeasta kartta-aineistosta: maaston
muodot, rantaviiva, lammet, suot, hiekkarannat, tiet ja polut, rakennukset ja noin 350 000 puuta (laserkeilauksen puustosta puolet) ovat oikeilla
paikoillaan. Pelin perusmekaniikka (hahmo, kävely, juoksu, kamera, kosketusohjaimet, äänet, asetukset ja valikot)
on otettu Normipäivä Saloisissa -pelistä.

Aloituspaikka: **64.432089 N, 26.886448 E** (ETRS-TM35FIN E 494 532, N 7 145 169), mökkitontti Äpätin
rannassa. Pelissä paikasta puhutaan kaikkialla Äpättinä (maastotietokannassa niemen nimi on Saunaniemi).

## Pelaaminen

Avaa projekti Godot 4.7:llä ja käynnistä (F5). Alussa valitaan, kuka mökin porukasta olet (Santtu, Marko,
Jaakko tai Jukka) ja ajankohta; muita ohjaa tietokone.

| Näppäin | Toiminto |
|---|---|
| W / S | kävele eteen / taakse |
| A / D | käänny |
| Shift | juokse (kuluttaa kuntoa), uidessa ui nopeammin |
| Välilyönti | hyppää |
| E | ota vapa alamökin itäpuolelta ja kalasta laiturilta (kumiveneessä Q); nouse kumiveneeseen / veneestä; veneessä W/S soutaa, A/D kääntää ja Q aloittaa tutkimusmatkan viinakätkölle; alamökissä istu lauteille, heitä löylyä, paista pyttipannua (Marko), keitä aamukahvit (Jukka), istu pöytään; halkovajassa halot syliin ja löylyhuoneessa halko kiukaaseen (sammunut kiuas sytytetään minipelillä); ylämökissä sängyn vieressä päikkärit ja yöunet, vaatekaapilla vaatteet päälle tai pois; mustikkamättäällä syö mustikoita; nuotiolla grillikatoksen takana makkaranpaisto (E) ja "Muistatko kun" -tarinat (Q); keittiön pöydässä Q: ysäritrivia; ylämökin edessä nurmella "pelaa": valitaan Spartan pinkiponki tai majavapallo; vedessä alamökin edustalla "pelaa": amerikanpallo tai frisbee (ota kiinni E:llä, heitä suunta- ja voimamittarilla) |
| A / D (minipelissä) | pöydässä ja lauteilla katse kääntyy (myös hiiren oikea nappi pohjassa korttipöydässä) |
| Q | kätköllä (saunan takana, rannan rinteessä tai tutkimusmatkan kätköllä) huikka viinaa (E = olut); huussin ovella kakkonen (E = ykkönen); ylämökin vaatekaapilla vaatteet päälle tai pois (sama kuin E; Happy Beachille lähdetään puettuna); veneessä tutkimusmatka viinakätkölle (uudelleen Q keskeyttää) |
| F | lopettaa huussin minipelin, rinteeseen virtsaamisen, rantatenniksen, majavapallon tai pallon heittelyn |
| Enter | keskustelu: kirjoita viesti, Enter lähettää ja Esc peruu; viesti näkyy puhekuplana hahmon yläpuolella ja luetaan ääneen puhesynteesillä |
| T (pohjassa) | kelaa aikaa 20-kertaisesti |
| M | kartta: rulla zoomaa, klikkaus asettaa kohteen kompassiin ja tutkaan |
| V | FPS / kolmas persoona |
| Esc | taukovalikko ja asetukset (Grafiikka: näkyvyysetäisyys 800 m – 9 km ja "Heikko kone" -painike; testi `tools/testit/asetustesti.gd`) |

Vedessä kahlataan (hidastaa syvyyden mukaan), ja yli 1,35 m syvässä uidaan. HUD näyttää lähimmän paikannimen,
sijainnin koordinaatteina, maaston pinnan, korkeuden merenpinnasta ja vedessä syvyyden.

## Alamökki: sauna, keittiö ja kätkö

Alamökin ovet ovat terassin puoleisella pitkällä sivulla katon alla (valokuva `20210709_171210.jpg`). Pelissä
alamökki on pidennetty törmään päin (9,1 m), jotta koko porukka mahtuu sisälle.

Sisällä on oma näkymänsä: kamera siirtyy huoneen yläkulmaan vastakkaiselle puolelle kuin pelaaja ja seuraa
pelaajaa sieltä, joten koko huone näkyy eikä kamera painu ahtaassa huoneessa pelaajan selkään. Ulos
tultaessa palataan tavalliseen kameraan. V vaihtaa sisälläkin FPS-näkymään.

- **Vasen ovi, keittiö:** keittiö oikealla, jääkaappi takanurkassa ja terassin pöydän kokoinen pöytä (1,5 × 0,8 m) penkkeineen järven puoleisen ikkunan edessä.
  - Vain Marko osaa kokata: hellalla paistetaan pyttipannua. Perunakuutiot pannulle, sipuli ja makkara joukkoon, kun perunat ovat kullanruskeita, ja annos lautaselle kananmunan ja punajuuren kanssa; liian kauan pannulla ja pyttipannu palaa.
  - Jukan erikoistaito on keittää aamukahvit liedellä (`scripts/kahvi.gd`): E nostaa pannun liedelle, kun vesi kiehuu, E lisää purut, ja kun kahvi kiehahtaa ja vaahto nousee, E nostaa pannun pois ennen kuin se kiehuu yli. Onnistunut pannu antaa neljä kuppia pöytään.
  - Pöytään istuva syö annoksen, jolloin kunto palaa täyteen, ja juo kupin kahvia, jolloin humala laskee. Hellaa käyttää kerrallaan yksi.
  - Pöydässä pelataan ristiseiskaa (`scripts/ristiseiska.gd`) kaikki neljä yhdessä: pöydässä istuvat ihmiset pelaavat itse, muiden puolesta tietokone, ja tietokoneen hahmot kävelevät pöytään.
  - Kortit pelataan pöydälle: rivit näkyvät pöydän keskellä ja kunkin käsi kuvapuoli alaspäin hänen edessään, joten muita pelaajia voi katsella pelatessa. Oma käsi on ruudun alareunassa.
  - Säännöt: ristiseiskan saanut aloittaa; seiskan tai rivin jatkon saa pelata, ja jos voi pelata, on pelattava. Kahdeksikkoa ei saa pelata ennen kuutosta eikä vitosta ennen kahdeksikkoa (rivi etenee 7, 6, 8, 5 ja siitä vapaasti). Ässä tai kuningas antaa lisävuoron. Jos ei voi pelata, edellinen pelaaja antaa valitsemansa kortin. Peli kiertää myötäpäivään.
  - **Pisteet:** ensimmäinen, jonka kortit loppuvat, voittaa kierroksen ja saa 0 pistettä; muut saavat yhden pisteen jokaisesta käteen jääneestä kortista. Pisteet summataan koko viikonlopun ajalta ja pidetään muistissa (`user://korttipelit.cfg`): sunnuntaina vähiten pisteitä saanut on ristiseiskan voittaja, ja tulos näkyy tarinan lopputuloksessa. Uusi viikonloppu (valikon aloitus) nollaa pisteet.
  - **Tuppi** kiertää myös myötäpäivään. Tupin tila (pisteet ja kesken oleva jako) tallentuu jokaisen siirron jälkeen, joten jos pelaaminen lopetetaan kesken, peli jatkuu samasta kohdasta; kesken jäänyt peli odottaa, kunnes joku istuu pöytään.
- **Oikea ovi, sauna:** pelkkä löylyhuone. Ovi on sisältä katsoen vasemmassa nurkassa ja kiuas heti oven oikealla puolella. Lauteet ovat perällä, ja niille mahtuu juuri neljä. Saunan ovelle kuljetaan katon alle jatketulla terassilla; räystäät ovat lyhyet eikä niiden alla ole tolppia.
  - **Lämmitys haloilla:** halot haetaan syliin halkovajasta (itäterassilla, E, neljä kerrallaan) ja lisätään kiukaaseen löylyhuoneessa (E kiukaan vieressä). Halko palaa 2,5 min, ja kiukaaseen mahtuu neljä. Tulen palaessa sauna lämpenee (piipusta nousee savua, luukusta hehkuu), ja sammuneena se jäähtyy; kylmässä saunassa löyly ei riitä hyviin löylyihin. Kun tuli hiipuu, saunoja muistutetaan lisäämään haloja, ja tietokoneen hahmot käyvät lämmittämässä. Moninpelissä tulen tila lähetetään muille.
  - **Sytytys (minipeli, `scripts/sytytys_game.gd`):** jos kiuas on sammunut ja halot ovat sylissä, E kiukaan vieressä avaa pesän. Pesään asetellaan pyramidiksi syttö (tuohi ja pilkkeet) ja klapit: alariville kolme paikkaa, päälle kaksi, jotka nojaavat kahteen alapaikkaan, joten tue ensin alta. Syttö kuuluu alarivin keskelle ja klapit sen sivuille ja päälle; klapi keskellä tukkii vedon ja ylhäällä oleva syttö syttyy hitaasti. **Pelti pitää muistaa avata (P):** kiinni ollessa savu täyttää saunan parissa sekunnissa ja yritys menee pieleen, ja jos peltiä ehtii vielä kesken syttymisen avata, tuli syttyy mutta savuttaa ja palaa lyhyemmin. A/D valitsee paikan, E asettaa, Backspace ottaa viimeisen pois, R tyhjentää, Enter raapaisee tulitikun, F lopettaa. Onnistunut sytytys antaa tulen palamaan haloja vastaavan ajan (täydellä asettelulla neljä halkoa, 10 min). Pelti sulkeutuu itsestään, kun tuli sammuu. Testi: `tools/testit/sytytystesti.gd`, kuvat `tools/testit/sytytys_kuvat.gd`. Kun tuli jo palaa, halko lisätään kiukaaseen suoraan.
  - Lauteille istutaan lähimmälle vapaalle paikalle, joten jos joku jo saunoo, viereen voi istua.
  - Saunominen on minipeli: lauteilla E heittää löylyä, ja kuumuus pitää pitää hyvien löylyjen alueella.
  - Liika löyly ajaa järveen. Pulahdus järveen saunan jälkeen antaa lisäpisteet.
  - Moninpelissä löyly tuntuu kaikilla lauteilla istujilla.
  - **Pyyhkeet (`scripts/pyyhkeet.gd`):** jokaisella on oma pyyhe naulakossa ulkoseinällä keittiön ja saunan ovien välissä. E kietoo sen lanteille ja ripustaa takaisin; pukeutuessa se palaa naulaan. Malli: 70 × 140 cm:n froteepyyhe koristenauhoineen, roikkuu pitkän sivun lenkistä. Testi: `tools/testit/pyyhetesti.gd`.
  - Kiukaassa on lasiluukku, jonka takana palaa, kun kiukaassa on tuli (`scripts/tuli.gd`, sama tuli nuotiossa).
  - **Työpuhelu saunassa (`scripts/tyopuhelu.gd`), vain Jaakolle:** kun Jaakko istuu lauteilla, puhelin soi 20–50 sekunnin kuluttua, enintään kerran päivässä. E vastaa: työasiat hoituvat (mainepisteet +2), mutta löylyt pilaantuvat (löylypisteet -6, kuumuus ja löyly laskevat). Q jättää vastaamatta: löylypisteet +3, mutta esimies voi jättää ärtyneen viestin (mainepisteet -2, joka toisella kerralla). Soitto päättyy itsestään vastaamattomana 10 sekunnissa. Jos Jaakkoa ohjaa tietokone, hän vain mutisee työpuhelusta. Lopputuloksessa näkyy vastattujen ja vastaamatta jätettyjen puhelujen määrä. Testi: `tools/testit/tyopuhelutesti.gd`.
- **Kätkö saunan takana:** piilossa havujen alla rinteessä alamökin oikealla puolella (saunan ovea katsottaessa), saunan takakulun muurin takana, on ehtymätön olut- ja viinakätkö (E olut, Q viina). Kompassin kätköosoitin näyttää lähimmän kätkön.
  - Mitä enemmän juo, sitä vaikeampi hahmoa on ohjata: ohjaus heittelee, kuva kahdentuu ja hahmo horjuu sivuttain. Raskaassa humalassa ohjaus kääntyy välillä väärin päin.
  - 3,6 promillesta ylöspäin sammutaan, kunnes humala laskee.
  - Humala haihtuu noin promillen neljässä minuutissa.

Hahmot eivät mene toistensa sisään: istuvaankaan ei voi kävellä, ja pöydästä tai lauteilta noustaan vapaaseen
kohtaan.

Testit: `tools/testit/alamokkitesti.gd`, `tools/testit/liiketesti.gd`, `tools/testit/ristiseiskatesti.gd` ja
`tools/testit/arkitesti.gd` (päikkärit klo 15-18 ja klo 16, välianimaatio, Jukan kahvihuuto, kahvit, mustikat, kätköosoitin ja saunan
lämmitys haloilla).

## Kalastus

`scripts/kalastus.gd` (Normipäivä-Vaalan soutuvene- ja rantakalastuksen mukaan; vapa `vapa.gd`, kalat `kala3d.gd`):

- **Vapa** nojaa halkovajan räystääseen alamökin itäpuolella. E ottaa sen mukaan, ja sen kanssa kävellään laiturille (E)
  tai soudetaan kumiveneellä (Q). Pelin jälkeen vapa palautuu paikalleen, samoin jos sen kanssa lähtee autoon, sisälle tai toiseen peliin.
- **Peli:** A/D suuntaa, E pohjassa kerää heiton pituutta (4–17 m) ja irrotus heittää. Kun koho sukeltaa, E tartuttaa.
  Väsytyksessä E pohjassa kelaa ja irti löysää: kireys pidetään vihreällä, sillä punaisella siima katkeaa ja löysällä kala karkaa. J avaa ohjeen, F lopettaa.
- **Kalat:** särki, ahven, lahna, made, hauki ja kuha. Syvemmällä (kumiveneellä) on enemmän haukia ja kuhia, ja matalalla auringolla kala syö nopeammin ja kuhaa tulee enemmän.
- Tarinatehtävä "kala"; lopputuloksessa on saaliin määrä ja suurin kala. Moninpelissä vapa on yhteinen ja näkyy haltijan kädessä kaikilla (koho vain omalla koneella).
- Testi ja kuvat: `tools/testit/kalastustesti.gd`.

## Mölkky

`scripts/molkky.gd`, ylämökin edessä samalla nurmella kuin Spartan pinkiponki (E ja pelivalinta):

- **Säännöt:** 12 numeroitua keilaa, etäisyys 3,5 m. Yksi kaatunut antaa numeronsa verran pisteitä, useampi kaatuneiden määrän. Tasan 50 voittaa, yli menevä putoaa 25:een, kolme hutia peräkkäin pudottaa pelistä. Kaatuneet nostetaan pystyyn siihen, mihin ne jäivät.
- **Heitto:** omalla vuorolla E asettuu viivalle, A/D suuntaa, E pohjassa kerää voimaa (vihreä merkki = eturivi) ja irrotus heittää. Humala heiluttaa suuntaa. Kapula ja keilat ovat fysiikkakappaleita.
- **Viikonlopun kilpailu:** sijoituksista 3/2/1/0 pistettä (`user://molkky.cfg`), ja lopputuloksessa ristiseiska ja mölkky lasketaan yhteen (`tarina.gd weekend_cup`).
- **Hävinnyt hakee halot:** tietokoneen hahmo lähtee pelin jälkeen halkovajalle. Pelaajan velka näkyy tehtävälistassa: haku tuo mainetta +2, unohtaminen vie päivän vaihtuessa 5.
- Moninpelissä heittäjän kone ratkaisee heiton ja lähettää tuloksen kaikille. Tarinatehtävä "molkky".
- Testit: `tools/testit/molkkytesti.gd`, `tools/testit/molkkymoninpeli.gd` (kaksi konetta) ja kuvat `tools/testit/pihapeli_kuvat.gd`.

## Nuotio ja ysäritrivia

- **Nuotiopaikka (`scripts/nuotio.gd`):** vesirajassa mökin länsipuolella (polku hiekkarannalta) on kivikehä, hiillos, liekit ja neljä istuinhirttä (paikat `mokki.gd` `fire_seats`). Pelaaja istuu omalle hirrelleen ja tietokoneen mökkiläiset tulevat istumaan ympärille (`ai.gd` `fire`). Kartalla "Nuotiopaikka".
  - **Makkaranpaisto (E nuotiolla, `scripts/makkara.gd`):** E pistää makkaran tikun päähän, A/D siirtää sitä nuotion yllä. Makkara kypsyy tasaisesti hiilloksella, mutta kaksi liekkiä vaeltaa nuotiossa: liekissä makkara kypsyy kovaa vauhtia ja noettuu, ja liekissä liian kauan pidetty makkara on palanut. E nostaa makkaran pois ja syö sen: raaka vie kuntoa, palanut ei hyödytä, nokinen ja vaisu on kelpo ja täydellisestä (vihreä alue, ei nokea) kunto palaa täyteen. Tarinatehtävä "makkara".
  - **"Muistatko kun" -muistelu (Q nuotiolla, `scripts/muistelu.gd`):** illassa on neljä tarinaa. Kolme kertoo joku muu ysärimuistona (puhekuplana) ja pelaaja valitsee, miten reagoi (1/2/3 tai A/D + E), neljännen kertoo pelaaja itse ja valitsee kerrontatavan. Jokainen valinta muuttaa illan tunnelmaa (-2..+2). Illan tunnelma vaikuttaa seuraavaan aamuun keskiyöllä (hyvä ilta +2 tai +4 mainepistettä, kiusallinen -3; vaikutus kerran päivässä, joten saman illan toistaminen ei kasvata sitä), tehtävälistan "Tunnelma"-riviin sekä pelin loppuun: lopputuloksessa on nuotiotarinoiden määrä ja tunnelma, ja hyvän tunnelman viikonlopun lähtöpuheessa muistellaan tunnetuinta tarinaa. Tarinatehtävä "muistelu" (vähintään kolme tarinaa).
  - **Kitara (G nuotiolla, `scripts/kitara.gd`, laulut `scripts/kitara_laulut.gd`):** kitara nojaa hirteen, ja G ottaa sen syliin. Kolme omaa laulua (Hiillos hehkuu, Äpätin laituri, Volvon takapenkillä): soinnut G, C, D ja Em ovat näppäimillä A S K L (tai nuolet, klikkaus, kosketus), ja ne painetaan, kun merkki on soittoviivalla. Porukka laulaa mukana: säkeistöt vuorotellen, kertosäkeet yhdessä (sanat nauhoitettu, `tools/puhe/nauhoita.py`). Väärä sointu antaa vain vähän pisteitä. Humalassa (yli neljännes täydestä) sormet lipsuvat väärään sointuun, mutta porukka laulaa silti. Vähintään 50 % nostaa illan tunnelmaa +2 ja 80 % +3 (päivän paras laulu ratkaisee). Soinnut lasketaan pelissä (Karplus–Strong), äänitteitä ei ole. Tarinatehtävä "kitara". Testi: `tools/testit/kitaratesti.gd`.
- **Ysäritrivia (Q keittiön pöydässä ja valinta 1, `scripts/lautapeli.gd`):** Trivial Pursuit -tyylinen lautapeli koko porukalla (tietokoneen hahmot tulevat pöytään). Kuusi aihepiiriä (urheilu, musiikki, elokuvat ja tv, tekniikka ja pelit, Suomi ja maantieto, mökkielämä), yhteensä 37 kysymystä 90-luvulta ja mökiltä. Vuorossa oleva saa kysymyksen aihepiiristä, josta hänellä ei vielä ole kiilaa: oikea vastaus antaa kiilan ja pitää vuoron, väärä siirtää vuoron. Ensimmäinen, jolla on neljä kiilaa, voittaa. **Vastaus kirjoitetaan chattiin** (Enter; kysymykseen on 45 s, E ohittaa); ääkköset, isot kirjaimet ja taivutus (esim. "Ranskan") eivät haittaa. Tietokone vastaa muiden puolesta hahmon taidon mukaan. Pelaajan voitto antaa 3 mainepistettä, ja voittajat näkyvät lopputuloksessa. Tarinatehtävä "trivia" (vähintään kolme oikeaa vastausta). Chat-vastaukset toimivat vain paikallisesti, eli muita ihmispelaajia ei oteta vastaajiksi.
- **Lautapelit (Q keittiön pöydässä):** Q avaa pelin valinnan (↑/↓ tai 1 = ysäritrivia, 2 = Afrikan tähti); E on edelleen korttipöytä. Tietokoneen hahmot tulevat pöytään kummassakin.
- **Afrikan tähti (`scripts/afrikantahti.gd`):** alkuperäisen lautapelin säännöt. Kartalla (Afrikan ääriviiva) on 26 punaista ympyrää (kaupunkia) ja lähtö/maali Tangeri ja Kairo; kaupunkeja yhdistävät maatiet (ilmaiset, pisteviiva), meritiet (100 £ satamasta lähtiessä) ja lentoreitit (300 £, ei noppaa), ja autiomaareiteillä on sinirenkaisia vankipisteitä. Joka kaupungissa on sokkona sinipuolinen kiekko (tähti, 2 rubiinia, 3 smaragdia, 4 topaasia, 3 rosvoa, 5 hevosenkenkää, 8 tyhjää): sen voi ostaa 100 £:lla tai odottaa ja heittää 4–6. Topaasi +300 £, smaragdi +600 £, rubiini +1000 £, rosvo vie kaikki rahat, hevosenkenkä käy tähden asemesta vasta kun tähti on löydetty. Kapkaupunki (ensimmäinen saa 500 £), Kultarannikko (jalokivi tuplana), Lagos (tyhjä kiekko = 3 vuoroa pois), Pyhä Helena ja Saharan autiomaa (vankina, kunnes noppa 1–2). Aloitusraha 300 £; voittaa se, joka vie tähden Tangeriin tai Kairoon ensimmäisenä. Peli on valikkopohjainen: ↑/↓ (W/S) valitsee, E vahvistaa, 1–9 valitsee suoraan tai klikkaa karttaa; tietokone pelaa muut. F nousee pöydästä, J avaa ohjeen.
- Testi: `tools/testit/nuotiotesti.gd` (makkaran kypsyminen ja palaminen, muistelun tunnelma ja päivän vaikutus, trivian vuorot ja voitto, Afrikan tähden arvonta, liikkuminen ja koko peli).

## Hahmot: vaatteet, kampaukset ja otteet (Normipäivästä, kevennettyinä)

- **Vaatteet (`scripts/vaatteet.gd`, `shaders/mpfb_paita.gdshader`, `mpfb_housut.gdshader`):** paidan helma, pyöreä pääntie, farkut tai suorat housut saumoineen ja lahje kengän päälle. Lasketaan kerran hahmotyyppiä kohden.
- **Kampaukset (`scripts/kampaus.gd`):** Happy Beachin naisilla nuttura, laineikas pitkä tukka ja Sinikan föönaus. Miesten tukka on mallin oma.
- **Otteet (`scripts/ote.gd`):** sormet kiertyvät veneen ratin, kaasukahvan, onkivavan, mailan, kitaran kaulan ja airojen ympäri.

## Äpätin satama ja muskelivene

- **Äpätin venesatama (`scripts/satama.gd`):** Äpätin niemen länsipuolen lahdessa maavallin (niemen harjanteen) takana (n. 120 m itään ja 25 m pohjoiseen mökiltä, tien vasemmalla puolella) on oikea pienvenesatama: pitkä pääsilta T-päällä (kansi 0,75 m vedenpinnan yläpuolella), sivulaituri pienveneille, soutuveneitä ja alumiinimoottoriveneitä kiinni laitureissa ja poijuissa, rannassa punamullattu venevaja, nostoramppi, kumoon käännettyjä veneitä telineillä, tynnyreitä, polttoainepumppu, pelastusrengas, lamput (yöllä päällä) ja kyltti "ÄPÄTIN VENESATAMA". Muskeliveneen paikka on pääsillan itäkyljessä. Mökkilaituri (kansi 0,42 m) on muskeliveneelle liian matala, joten sinne ei telakoida; se jää kumiveneelle. Kartalla "Äpätin venesatama (maavallin takana)".
- **Muskelivene (`scripts/muskelivene.gd`, toteutus Normipäivä Saloisissa -pelin muskeliveneestä):** punavalkoinen nopea moottorivene (7 x 2,4 m, perämoottori "300", rattiin kääntyvä ratti, tuulilasi, istuimet, vanavesi ja keulan roiskeet). Vene on aina jossain satamassa: aluksi Äpätin venesatamassa pääsillan kyljessä. E laiturilla veneen luona nousee kuljettajaksi (pelaaja istuu oikealle penkille), W/S kaasu ja peruutus (huippu n. 60 km/h), A/D ohjaa, V vaihtaa näkymää, ja humala heiluttaa ohjausta (ohjaus vaeltaa ja ratti nykäisee välillä). Keula nousee kiihdyttäessä, vene kallistuu käännöksessä. Ääni Normipäivästä: starttimoottori ja V8 kerroksina (tyhjäkäynti ja ajo, `scripts/moottori.gd`) kierrosten mukaan, ja vauhdissa keula iskee aaltoihin. Kompassi osoittaa toiseen satamaan. **G kytkee automaattiajon** toiseen satamaan: vene liukuu laiturista irti, ajaa A*-reittiä syvässä vedessä (rannasta ja laiturirakenteista pidetään etäisyyttä) ja telakoituu itse. Rannan esto: rungon ympärillä pitää olla 4 m syvää vettä (satamapaikan lähellä 0,8 m), joten venettä ei saa jumiin Happy Beachin matalikolle.
  - **Malli (`scripts/muskelivene_malli.gd`, `shaders/vene_pinta.gdshader`, Normipäivästä):** laskettu V-pohjainen runko, keulakaide, kuppi-istuimet, mittaristo, V8-perämoottori, tikkaat ja lippu. Kuljettajan kädet ovat ratilla ja kaasukahvalla. Satamassa vene on köysillä pollareissa ja lepuuttajat laiturin puolella. Verkot lasketaan ensimmäisellä kerralla ja luetaan sen jälkeen levyltä (`mesh_bundle.gd`).
  - **Vene kulkee vain syvässä vedessä** (pohja alle -0,4 m: keula, perä, kyljet ja keskipiste tarkistetaan) ja törmää laitureihin ja lohkareisiin; matalikolle ei pääse.
  - **Veneen voi jättää vain satamaan:** E ajaessa telakoi Äpätin venesatamaan tai Happy Beachin laiturille (alle 12 m paikasta ja alle 3 m/s), vene liukuu paikalleen ja pelaaja nousee laiturille. Muualla E antaa ilmoituksen; mökkilaiturin lähellä: "Mökkilaituri on liian matala muskeliveneelle". Vene jää sinne, mihin sen jättää, eli Happy Beachin laiturilta voi ajaa takaisin Äpättiin. R tai hahmon vaihto palauttaa veneen Äpätin satamaan.
  - **Happy Beachin laituri** (`happybeach.gd` `jetty_mooring`): venepaikka laiturin kaakkoispuolella, vesi yli 0,5 m syvää. Matka Äpätistä n. 540 m (reitti kulkee koko matkan vähintään 0,67 m syvässä vedessä, testattu).
  - **Laiturin malli (`scripts/laituri_malli.gd`):** lankkukansi, paalut ja ristituet, köysikaide, pollarit, rengaslepuuttajat, tikkaat, pelastusrengas, lyhdyt, soutuvene ja poijut.
  - Karttamerkit: "Muskelivene" ja "Äpätin venesatama (maavallin takana)". **Moninpeli kuten auto:** kun joku nousee veneeseen, hän lähettää viestin "vene" (ajajan hahmo) ja veneen tilan 12 kertaa sekunnissa ("vene_s": paikka, suunta, nopeus, kääntönopeus); muilla koneilla vene on kaukoajettu (`remote`, liukuu verkon tilaan), ja niiden pelaaja istuu kyytiin (`board_passenger`) ja tietokoneen hahmot istuvat penkeille. Ajon päättyessä (telakointi) lähtee viesti "vene" `on: false` ja satamapaikka (`at`): vene siirtyy sinne kaikilla koneilla ja kyytiläiset nousevat laiturille. Neljä penkkiä: 0 kuljettaja, 1 kaverin penkki, 2 ja 3 takapenkki; kyytiläisten penkki on hahmon järjestys muiden kuin kuljettajan joukossa (`_boat_slot`), sama kaikilla koneilla. Toisin kuin autossa porukka istuu näkyvissä (ei piilossa). Kun porukka nousee Happy Beachin laiturille, he odottavat siellä ja palaavat pihalle, kun vene on taas Äpätin satamassa. Testi simuloi viestit (`_remote_motorboat`), kaksikoneinen testi vaatii palvelimen.
  - `on_foot.gd`: uusi `vehicle`-tila (hahmo istuu ajoneuvon penkillä, `seat_global()`), jota vene käyttää.
- Testi: `tools/testit/muskelivenetesti.gd` (satama ja paikat, nousu ja ajo, telakointi vain satamiin, reitti Happy Beachille syvässä vedessä, paluu).

## Traileri ja traileribiisi

`tools/traileri/` tekee pelikuvasta trailerin Godotin Movie Maker -tilalla (ks. `tools/traileri/LUEMINUT.md`): norpat saapuvat
mökille torstai-iltana (saapumiskohtaus `scripts/saapuminen.gd`, sama näytetään uuden pelin alussa), ja sen jälkeen näytetään mökin
minipelit: Spartan pinkiponki, amerikanpallo, pyttipannun paisto, virtsaaminen rinteeseen, ristiseiska, päikkärit, tutkimusmatka ja
viinakätkön etsintä, nuotiolla istuskelu ja vihainen työpuhelu. Lopuksi neljä norppaa laulaa oodin
Oulujärvelle terassilla auringon laskiessa. Trailerin ääninä on vain biisi (`docs/traileri/biisi.md` sisältää Suno-yhteensopivat
sanat ja tyylikehotteen Popeda-henkiselle suomirock-kappaleelle; `tools/traileri/kokoa.sh` liittää kappaleen videoon).

**Saapumiskohtaus:** uuden pelin alussa (valikko: Aloita peli) norpat ajavat torstai-iltana mökin pihaan (sauna on kylmä), nostavat kaljakorit takakontista,
kantavat ne terassille ja kaikki heittävät vaatteet pois; kiuas jää sammuksiin, ja tulen pelaaja sytyttää itse. E tai välilyönti ohittaa.
Kohtauksen ajan soi tunnusmusiikki (Oulujärven norpat), joka häipyy hiljalleen pois (9 s), kun ohjaus vapautuu.

## Pankkiautomaatti, yöunet ja saunan sytytys

- **Pankkiautomaatti** (`happybeach.gd` `_atm`, `baari.gd` `atm_withdraw`): Happy Beachin itäpäädyn seinässä kulman takana piilossa tieltä. E antaa 20 € pelirahaa (pajatso, hedelmäpeli, pokeri) kerran päivässä.
- **Yöunet oodin jälkeen** (`oodi.gd` -> `main.gd` `go_to_bed`): kun oodi on laulettu, tietokoneen hahmot kävelevät ylämökkiin nukkumaan ja pelaaja saa yöversion nukkumisesta (`paikkarit.gd`, 16 s): kamera kulkee viiden kuvan läpi ovelta sänkyjen väliin, nukkujiin ja ikkunalle, yöpöydän lamppu sammuu ja huone jää kuutamon varaan. Herätessä kello on 7.00 (ei verkkopelissä), kunto täynnä ja humala poissa. Huoneessa on vaaleansininen puolipaneeli ja valkoiseksi maalattu hirsiyläosa, lankkulattia, kattopalkit, ovi metsän puoleisella seinällä ikkunaa vastapäätä, ikkunassa oikea järvinäkymä (SubViewport, kamera mökin ulkopuolella), kahden hengen sänky, vuodesohva ja Jukan nukkumapaikka lattialla (vain yöllä), yöpöytä, hylly ja kuvat.
- **Saunan tuli** sammuu nyt: tietokone hakee haloja vasta, kun kiuas on sammunut ja sauna jäähtynyt alle 60 asteen, joten pelaaja ehtii sytyttää tulen minipelillä (sytytys tarjolla, kun tulta on alle yhden halon verran jäljellä).
- **Häviöruudulla** vain E aloittaa uuden pelin. Testi: `tools/testit/yotesti.gd`.

## Satamatie ja Happy Beachin satama

- **Sataman tie:** Äpätintie ja sen jatke satamaan on raivattu puista (`satama.gd` `ROAD_LINE`, 5 m keskiviivan molemmin puolin),
  joten autolla voi ajaa täyttä vauhtia (80 km/h) mökin ajouralta Äpätin venesatamaan. Testi: `tools/testit/satamatie_testi.gd`.
- **Happy Beachin satama** (`happybeach.gd` `_marina`, satelliittikuvan mukaan): suorakaiteen muotoinen allas, jota rajaavat louhikkoaallonmurtajat
  (rantapenger ja itäkärki, pohjoinen murtaja, länsimuuri; sisääntulo idässä), kaksi kelluvaa päälaituria sormilaitureineen, pysäköintialue ja nostoramppi länsipäässä, lamput ja kyltti. Muskeliveneen paikka on entisen laiturin kyljessä
  altaassa (`MARINA_LINES` antaa automaattiajon väistöalueet).

## Huussi ja pitkospuut

Huussi on saunan itäpuolella aivan rinteen reunassa, takaseinä rinnettä vasten. Saunan ovea ulkoa katsottaessa
kulku huussille lähtee alamökin oikealta puolelta: saunan oven edustalta takapäädyn halkopinon ohi saunan taakse,
ja takakulun päästä pitkospuut nousevat kaivannon muurin yli ja kulkevat rinteen reunaa pitkin huussin ovelle.
Alamökin vasemmalla (järven) puolella oleva etu- ja itäterassi on suljettu takaa: sieltä ei ole kulkua huussille
eikä saunan taakse.

- **Huussi** (`scripts/wc_game.gd`, Normipäivä Saloisissa -pelin vessaminipeli huussiversiona): ovella E on ykkönen ja Q kakkonen.
  - Ykkösessä suihku pidetään reiässä (WASD tai hiiri); tähtäin vaeltaa, humalassa enemmän.
  - Kakkosessa ponnistetaan vihreällä (E / välilyönti) kolme kertaa ja revitään paperia (E arkki, välilyönti valmis).
  - Sotkusta Santtu huomauttaa.
- **Rinteeseen virtsaaminen** (`scripts/rinnepissa.gd`): pitkospuiden alussa ennen huussia E aloittaa.
  - W/S nostaa ja laskee kaarta, A/D kääntää. Suihku lentää heittoliikkeenä ja osuu maastoon, ja märät läikät jäävät maahan.
  - Kaaren pituus ja hahmon ennätys näkyvät ruudulla.
  - **Markon erikoiskyky:** suuri kaari 5 metrin päähän; muilta onnistuu noin 2 m. Humala heiluttaa suihkua.
  - **Mustikat** (`scripts/mustikat.gd`): metsässä mökin ympärillä on mustikkamättäitä. Mättään vieressä E syö kourallisen, ja jokainen kourallinen (enintään 10) pidentää kaarta. Muiden kaari kasvaa noin 3,4 metriin, mutta Markon kaareen ei ylletä. Vaikutus hiipuu hiljalleen, ja syöty mätäs kasvaa marjat takaisin muutamassa minuutissa.
  - Moninpelissä suihku näkyy kaikilla: kulma ja lähtönopeus lähetetään muille, ja kaari lasketaan jokaisella koneella hahmon paikasta.

Tietokoneen hahmot käyvät huussissa samaa reittiä saunan takaa. Testi: `tools/testit/huussitesti.gd`.

## Hiekkaranta ja viinakätkö

Äpätin itärannan hiekkarannalle (`scripts/ranta.gd`) ei ole merkittyä polkua. Ylämökiltä kuljetaan noin 200 m
metsän läpi itä-kaakkoon ja Äpätintien yli törmän reunalle, ja sieltä vinosti rinnettä alas. Kätköosoitin
(kompassin keltainen merkki) näyttää lähimmän viinakätkön suunnan ja matkan: saunan takana olevan tai rannan.

- **Viinakätkö** (64.431214 N, 26.889959 E) on rinteessä, kun laskeudutaan rannalle: lahonnut
  puulaatikko havujen ja kivien alla, viinapulloja ja oluita. Ehtymätön kuten saunan kätkö (E olut, Q viina).
- **Hiekkaranta** törmän juurella: kuiva ranta on hiekkaa, rannassa ajopuu ja kiviä. Pohja on hiekkaa ja syvenee
  loivasti: ensin kahlataan, ja noin 18 m rannasta pääsee uimaan.

Testi: `tools/testit/rantatesti.gd` (`--headless --fixed-fps 60`), kuvakaappaukset `tools/testit/ranta_kuvat.gd`.

## Tutkimusmatka kumiveneellä

Lahden lounaisrannalla on viinakätkö (**64.431793 N, 26.884539 E**, n. 100 m mökiltä lounaaseen),
jonne ei kulje polkua: sinne mennään kumiveneellä (`scripts/tutkimusmatka.gd`). Veneessä Q aloittaa
tutkimusmatkan. Alkuun soi pätkä Vangeliksen Chariots of Firea ja sitten samanhenkinen generoitu jatko, ja koko porukka tulee veneen vanavedessä: tietokoneen hahmot
kahlaavat veteen ja uivat jonossa veneen perässä sen kulkemaa reittiä (vanavedessä jaksaa, kunto ei kulu).
Kompassin kätköosoitin näyttää matkan ajan tutkimusmatkan kätköä.

- Reitti: mökin edestä ensin ulos lohkareiden ohi, länteen ja rantaa pitkin lounaaseen (n. 115 m, soutu
  runsas minuutti tavallista vauhtia). Vettä riittää koko matkalla.
- Puheet ja musiikki eivät soi päällekkäin: alussa huudetaan (puhesynteesi lukee huudot), ja musiikki alkaa
  vasta huutojen jälkeen (n. 8 s, kun puhesynteesi on vaiennut). Soudun aikana porukka juttelee puhekuplin
  (n. 14 s välein), mutta niitä ei lueta ääneen musiikin aikana. Perillä musiikki häivytetään (1,5 s), sitten
  ensimmäinen huutaa "Maata näkyvissä!" ja kätköllä keskustelu jatkuu ääneen.
- Kun musiikki soi, taustaäänet ja efektit (Ambience- ja SFX-väylät) vaikenevat; kun musiikki häivytetään, ne
  palaavat samassa tahdissa.
- Perillä porukka nousee 11 m rantaa ylös kätkölle juhlimaan: lahonnut puulaatikko havujen alla kuten rannan
  kätkö, ehtymätön (E olut, Q viina).
- Juhlien (n. 45 s) jälkeen paluu porukassa: tietokoneen hahmot kahlaavat takaisin veteen ja uivat taas jonossa
  veneen perässä, kun vene soudetaan mökille, nyt tavallisessa äänimaisemassa ilman musiikkia. Kun vene on
  lähtöpaikalla, matka päättyy ja hahmot palaavat omiin puuhiinsa (myös 4 min jälkeen, jos kukaan ei souda).
- Veneessä uudelleen Q keskeyttää matkan (myös paluun). Moninpelissä aloitus ja keskeytys lähtevät kaikille, joten musiikki
  soi kaikilla, ja hostin tietokone ohjaa vapaita hahmoja.
- **Musiikki** (`scripts/retkimusiikki.gd`): alkuun n. 23 s Chariots of Firea, sitten peli jatkaa
  samanhenkisellä generoidulla musiikilla perille asti.
  - Pätkä: `assets/music/chariots_of_fire_alku.ogg` (24 s, OGG Vorbis q5, 450 kt, normalisoitu -3 dBFS:ään,
    ei vahvistusta pelissä). Intron viimeisestä iskusta (0:20) pianoteeman kohdalla (0:29) ristihäivytyksellä
    täyden teeman alkuun (1:07) ja neljä tahtia teemaa; fraasin lopussa (22,7 s) generoitu jatko alkaa omalla
    iskullaan ja pätkä häipyy 1,6 s:ssa. Leikattu aiemmasta koko kappaleen tiedostosta (`oggdec`, Python,
    `oggenc -q 5`). Jos pätkää ei ole, generoitu soi alusta asti.
  - Generoitu: `assets/music/retkimusiikki_silmukka.ogg` (n. 28 s saumaton silmukka, 22 kHz mono, OGG Vorbis
    q3, 145 kt). Des-duuri, 69 bpm, teeman sointukierto jatkuu pätkän jälkeen viidennestä tahdista: pianon
    kahdeksasosaostinato, CS-80-tyylinen messinkimatto ja kellot joka toisella tahdilla, ei kaikua.
  - Kevyt: generoitu silmukka lasketaan valmiiksi työkalulla
    `godot --headless --path . -s tools/retkimusiikki.gd` (vaatii `oggenc`:n, `brew install vorbis-tools`),
    joten pelin aikana ei lasketa mitään eikä väylillä ole efektejä. Selaimessa äänet soitetaan selaimen omalla
    Web Audiolla (Godotin näytetoisto, oletus selaimessa): aiemmin ääni miksattiin säikeettömässä buildissa
    pääsäikeessä, jolloin jokainen pitkä ruutu (käynnistys, tutkimusmatka) säröytti äänen. Näytetoisto ei tue
    väyläefektejä. Musiikin aikana vain puhesynteesi on hiljaa; taustaäänet ja efektit soivat ennallaan. Pätkä ja silmukka ladataan taustalla huutojen aikana ja vapautetaan muistista heti, kun ne
    ovat soineet. Ääniajuri soittaa silmukkaa näytteen tarkkuudella, joten rytmi ei riipu ruutunopeudesta.

Testi: `tools/testit/retkitesti.gd` (`--headless --fixed-fps 60`): autopilotti soutaa reitin, uimarit pysyvät
vanavedessä ja juttelevat soudun aikana, porukka nousee kätkölle ja pelaaja ottaa huikan, Vangelis-pätkän jälkeen
generoitu silmukka jatkaa ja pätkä on vapautettu muistista, matkan alussa ei ole pitkiä ruutuja, alussa huudot ennen musiikkia ja musiikin aikana ei
puhuta ääneen, perillä puheet ääneen heti, musiikin häivyttyä maailman äänet palaavat, ja paluulla porukka ui vanavedessä mökille tavallisessa äänimaisemassa; lisäksi kumiveneen rakenne (soutajan jalat
veneen sisällä pohjan päällä).

## Pallopelit: pelataan yhdessä

Kaikissa pallopeleissä on samat säännöt: pelataan yhdessä eikä vastakkain, sarjan pituus lasketaan (lyönnit tai
onnistuneet heitot), ja pisin sarja on pelin yhteinen ennätys. Uusi ennätys on kaikkien voitto, muuten kaikki
häviävät. Peli valitaan E:llä (`scripts/pelivalinta.gd`): ylämökin edessä nurmella Spartan pinkiponki tai
majavapallo, vedessä alamökin edustalla amerikanpallo tai frisbee. Valinta: ↑/↓ ja E, numero tai klikkaus; F peruu.
Kentillä ei ole rajoja eikä kylttejä, ja ennätys näkyy pelin kehotteessa.

## Rantatennis ylämökin edessä

Ylämökin maanpuoleisella sivulla on tasainen nurmikenttä (14 × 9 m, ilman merkintöjä), jossa pelataan
Spartan-rantatennistä isoilla puumailoilla (`scripts/rantatennis.gd`). Peliä ei pelata vastakkain, vaan koko
porukka yrittää yhdessä pitää pallon ilmassa: lyönnit lasketaan, kunnes pallo osuu maahan. Ennätys on yhteinen. Uusi ennätys tarkoittaa, että kaikki voittivat; muuten kaikki hävisivät.

- Kentällä E ja valinta "Spartan pinkiponki" aloittaa: tietokoneen hahmot tulevat paikoilleen mailat kädessä (pihalta portaita ylös).
- E syöttää ja lyö. Pallo lähtee sille, jota kohti hahmo katsoo. Keltainen rengas näyttää, mihin sinulle tuleva
  pallo putoaa.
- Lyönnit lasketaan pallon radasta (Normipäivä-Vaalan pihapingiksen tapaan): E aloittaa lyöntiliikkeen, ja osuma
  ratkeaa vasta, kun maila ehtii palloon (0,17 s). Lyönti pitää siis aloittaa ennakoiden, ja myöhässä tai liian
  aikaisin aloitettu lyönti menee ohi. Laji valitaan osumakohdan mukaan: kämmen (pallo oikealla), rysty (vasemmalla)
  tai ylälyönti (korkealla). Mailakäsi kulkee taka-asennosta pallon kohdalle ja saattoon, ja hartiat kiertyvät
  mukana. Pallon tullessa maila nousee valmiiksi taka-asentoon. Ulottuvuus mitataan jaloista, joten hypyllä
  (välilyönti) yltää korkeisiin palloihin; tietokone ennakoi lyönnit samalla tavalla ja hyppää korkeille palloille.
- Tietokoneen hahmot juoksevat pallon alle ja lyövät useimmiten. Humala heikentää kaikkien tarkkuutta.
- F tai kentältä poistuminen lopettaa pelin.
- Moninpelissä kaikki pelaavat samaa peliä samalla pallolla: kaverit liittyvät kentällä E:llä, ja pallo
  kulkee koneelta toiselle. Host pitää kirjaa pelaajista ja ohjaa tietokoneen hahmoja. Jokainen lyönti
  lähetetään kaikille, ja kukin kone laskee saman lentoradan; pallon putoamisen ratkaisee sen kone, jolle pallo
  oli menossa. Lyöntimäärä ja ennätys ovat kaikilla samat.

Testit: `tools/testit/tennistesti.gd` (`--headless --fixed-fps 60`) ja kahden koneen
`tools/testit/tennismoninpeli.gd` (ohjeet tiedoston alussa), kuvakaappaukset `tools/testit/tennis_kuvat.gd`.

### Amerikanpallo ja frisbee vedessä

Vedessä alamökin edustalla, 20-30 m rannasta, jossa vettä on 0,7-1 m, heitellään amerikkalaista jalkapalloa
(`scripts/amerikanpallo.gd`) tai frisbeetä (`scripts/frisbee.gd`); molemmat perivät heittopelin
(`scripts/heittopeli.gd`). Vedessä E avaa valinnan, ja tietokoneen hahmot kahlaavat paikoilleen.
- Kiinniotto: E oikealla hetkellä, kun pallo tai kiekko on käsien ulottuvilla (keltainen rengas näyttää tulokohdan).
  Liian aikaisin tai myöhään painettu E ei ota kiinni, ja veteen pudonnut heitto päättää sarjan.
- Kiinni otettu pallo jää käteen rinnan eteen: saa kääntyä ja tähdätä rauhassa sitä kaveria kohti, jolle heittää.
- Kädet pallon radasta (kuten pinkipongissa): pallon kohteen kädet nousevat kohti tulevaa palloa, kiinniotossa ne
  ovat pallon kohdalla, ja pallo pidetään molemmin käsin rinnan edessä; heitossa kädet vapautuvat heittoliikkeeseen.
- Heitto: E aloittaa suuntamittarin (osoitin heiluu, vihreä keskellä) ja E pysäyttää; sitten voimamittari (palkki
  täyttyy ja tyhjenee, merkki näyttää matkaan tarvittavan voiman) ja E pysäyttää. Suunnan virhe kääntää heittoa sivuun,
  voiman virhe lyhentää tai pidentää sitä. Humala nopeuttaa ja heiluttaa osoittimia.
- Tietokone ottaa kiinni useimmiten ja heittää hetken tähdättyään. Pallo lentää spiraalina; frisbee liitää
  loivemmin ja pidemmälle ja pyörii vaakatasossa. Pudonnut pallo tai kiekko kelluu, ja uuden sarjan aloittaa se,
  jolle heitto oli menossa.
- Ennätys on onnistuneiden heittojen pisin sarja, kummallakin pelillä oma. Moninpelissä heitot, kiinniotot ja
  putoamiset kulkevat kaikille. F lopettaa.

Testi: `tools/testit/heittelytesti.gd` (`-- frisbee` frisbeelle; kuvat ilman `--headless`, perään `-- <peli> <kansio>`).

### Majavapallo: pingismaila häntänä

Spartan pinkipongin kentän vieressä ylämökin edessä on oma majavapallokenttä: 8 × 6 m nurmea ilman merkintöjä
(`scripts/majavapallo.gd`, pohjana `pallopeli.gd`). E ja valinta "Majavapallo" aloittaa,
ja kukin kävelee kentälle ja menee siellä nelinkontin: pakaroiden väliin asetettu pingismaila on majavan häntä (varsi
pakaravaossa selän suuntaisesti taakse, lapa vaakana leveä puoli ylöspäin). Pöytää ei ole.
- Pallo lyödään lanteita heilauttamalla ja lähtee sinne, minne takapuoli osoittaa, joten pelaajat ovat takapuolet
  keskelle päin. E heilauttaa lanteita: vartalo kallistuu pallon puolelle, lantio työntyy taakse ja lapa nousee
  palloa kohti. Konttaaja liikkuu hitaasti (W/S, A/D kääntää).
- Pelataan yhdessä kuten muissa pallopeleissä: lyönnit lasketaan, ja pisin ralli on yhteinen ennätys. Pallo saa
  pompata ruohossa kerran (myös suoraan ilmasta saa lyödä); keltainen rengas näyttää omalle vuorolle tulevan pallon
  ensimmäisen pompun. Toinen pomppu, karkaaminen tai lyömättä jääminen päättää rallin, ja seuraavaksi syöttää se,
  jolle pallo oli menossa.
- Pingispallo on kevyt: lentoradassa on ilmanvastus (sama laskenta kaikilla koneilla). Tietokoneen hahmot konttaavat
  niin, että maila on pallon tulokohdassa; humala heikentää osumia. F lopettaa.
- Liike pallon radasta (kuten pinkipongissa): heilautuksessa lapa tähdätään siihen kohtaan, jossa pallo on
  heilautuksen keskellä, sivusuunnassa ja korkeudessa (matalalle pallolle lapa alas, korkealle ylös). Pallon
  tullessa kohteen lapa kääntyy valmiiksi tulokohtaa kohti. Tietokone ennakoi kuten pelaaja: heilautus alkaa, kun
  pallo on heilautuksen keskellä ulottuvilla, ja osuma ratkeaa heilautuksen osuvassa osassa. Osuma lasketaan
  edelleen etäisyydestä häntäluuhun (enintään 0,7 m), joten lapa ei aina ole osumahetkellä täsmälleen pallossa.
- Moninpelissä kuten muissa pallopeleissä: lyönnit ja rallin loppu kaikille, tilanne hostilta.

Testi: `tools/testit/majavapallotesti.gd` (`--headless --fixed-fps 60`), kuvakaappaukset `tools/testit/majavapallo_kuvat.gd`.

## Mökillä alasti, Happy Beachille puettuna

Porukka (Santtu, Marko, Jaakko ja Jukka) on Normipäivän MPFB-hahmoja kuten muutkin, ja mökillä ollaan suomalaiseen
tapaan alasti ja paljain jaloin (`scripts/porukka.gd` `look`). Happy Beachille ei lähdetä alasti: autoon tai
muskeliveneeseen nousu mökin päästä estetään, kunnes on pukeutunut. Ylämökin vaatekaapilla E (tai Q) pukee t-paidan, farkut ja kengät
(`dressed`) ja riisuu ne taas, kun palataan. Kun pelaaja pukeutuu tai riisuutuu, tietokoneen hahmot käyvät ylämökissä
tekemässä samoin (`ai.gd` `change_clothes`), ja mökille palattua ne käyvät riisuutumassa itse. Jos joku ei ehtinyt
ylämökkiin ennen lähtöä, hän nousee kyytiin puettuna. Lauantain tarinassa on tehtävä "Pukeudu ylämökissä".
Saapumiskohtauksessa vaatteet heitetään pois pihalla, ja loppukohtauksessa puetaan ennen autoon nousua.
Tila kulkee moninpelissä hahmon tilan mukana. Testi: `tools/testit/vaatetesti.gd`, kuvat `tools/testit/mpfb_kuvat.gd`.

Hahmomallit ovat Normipäivä-Vaalan uusimpia (MPFB-rungot, `_lisa.glb`-lisäosat: paljaat jalkaterät ja sukuelimet,
jotka roikkuvat ja heilahtavat liikkeessä, sekä maltillinen karvoitus ihon varjostimessa). Sänkiparta piirretään ihoon
maskina (`scripts/parta.gd`).

## Tarina: mökkiviikonloppu torstaista sunnuntaihin

Valikon oletusajankohta "Mökkiviikonloppu to–su (tarina)" alkaa torstaina klo 16 (`scripts/tarina.gd`). Joka päivä on omat
tehtävät hahmon mukaan, ja ne näkyvät vasemmalla (J piilottaa): torstaina halot, kätkö, sauna, uinti, huussi; perjantaina
pöydän pelit, mustikat, rinne ja Markon pyttipannu; lauantaina tutkimusmatka, kätkön haku, Happy Beach (baari ja karaoke) ja
auringonlasku; sunnuntaina viimeiset uinnit, löylyt ja kortit. **Spartan pinkiponki (rantatennis)** vaatii torstaina 30 lyöntiä
putkeen ja joka päivä 20 lisää (50, 70, 90); **amerikanpallo** torstaina 10 heittoa ja joka päivä 10 lisää
(20, 30, 40). **Tutkimusmatka ja kätkön haku:** kun tutkimusmatkan kätköltä on haettu viinaa (E olut, Q viina), oman kätkön
tekeminen avautuu (`scripts/omat_katkot.gd`): sopivassa metsän, kallion tai aukean kohdassa mökin lähellä (alle 250 m) E kaivaa uuden
viinakätkön (enintään 6, tallentuvat). Kompassi näyttää lähimmän kätkön. Testit: `katkotesti.gd`, `korttitallennustesti.gd`. **Joka päivä päikkärit ylämökissä klo 15–18** (Jukka keittää
kahvit sen sijaan). Päivä vaihtuu keskiyöllä (edellisen päivän tulos ilmoitetaan), ja sunnuntaina klo 21 viikonloppu päättyy
lopputulokseen; sen jälkeen peli jatkuu vapaana. Muilla alkuhetkillä tarina ei ole päällä.
Testi: `tools/testit/tarinatesti.gd`.

## Happy Beach ja autoajelu

Camping Happy Beach on oikeasti Säräisniemessä (Vankkuritie 1, 64.4535 N, 26.7891 E, n. 5,3 km mökiltä). Pelissä se on
tiivistetty kävelyalueen sisälle Siperianrannan hiekkarannan törmälle (n. 700 m mökiltä luoteeseen,
`scripts/happybeach.gd`, `scripts/reitti.gd`): ravintola ja baari terasseineen (oikeat aukioloajat: ma–to 9–14, pe–la 9–21,
su suljettu; E ostaa oluen), kioski ja vastaanotto, kolme mökkiä, kolme asuntovaunua, lippu, auringonlaskupenkit, pitkospolku
rantaan, aurinkotuolit hiekalla ja laituri. Tie Vankkuritie on rakennettu olemassa olevan polun kohdalle.

**Ravintola** on erillinen sisätila (Normipäivän Siitarin tapaan, `scripts/happybeach.gd`, `scripts/baari.gd`): pihalla ei ole
baaria, vaan terassin ja parkkipaikan ovella E astuu sisään (aukioloaikoina). Sisätila on oma "taskunsa" taivaalla, ja kamera
katsoo ylhäältä. Sisällä on baaritiski ja baarimikko (tilausvalikko: olut, lonkero, siideri, viinapaukku; kahvi ja pulla sekä
hampurilainen palauttavat kuntoa ja selvittävät), karaokelava (laulu menee osumalla E:llä tahtiin, tehtävä), tanssilattia
diskopalloineen, **Sinikka** baaritiskillä (juttelu, drinkin tarjoaminen, yhteistanssi), pöytäseurue ja kaksi korttipelaajaa
(juttelu, korttipelin katselu), jukeboksi (pelin musiikkikappaleet, disko pyörii musiikin ajan), pajatso, hedelmäpeli (`scripts/hedelmapeli_game.gd`, RAYn vanha kolmirullainen peli: 24 symbolia rullalla oikeine määrineen, panos 1–3 € (W/S), rullien lukitus hävityn kierroksen jälkeen, ei tuplausta) ja **pokeri** (`scripts/pokeri_game.gd`, Coinline Casino -jokeripokeri, 52 korttia ja villi jokeri: panos 1–5 € (W/S), E jakaa viisi korttia, 1–5 / klikkaus / A/D + välilyönti pitää kortin, E vaihtaa loput; pienin voittava käsi on kaksi paria, päävoitto 50 × panos viitosilla tai värisuoralla; voiton voi tuplata, jos se on enintään puolet päävoitosta: A/← = pieni, D/→ = suuri, musta seiska vie ja punainen seiska päättää tuplauksen voitot talteen) länsiseinällä rivissä pajatso, hedelmäpeli, pokeri, jukeboksi. Ovelta E poistuu ulos.

**Pelien ohjeet (`scripts/ohje.gd`):** jokaisella pelillä (pajatso, hedelmäpeli, videopokeri, karaoke, tanssi, ysäritrivia, Afrikan tähti, Muistatko kun, korttipelit) on lyhyt ohjeruutu: tavoite, näppäimet ja voittotaulukko. Ohje on aina piilossa, eikä mikään peli avaa sitä itsestään: **J** avaa sen pelin aikana (sama näppäin, joka pääpelissä piilottaa tehtävälistan) ja sulkee sen. ↑↓ vierittää, E / Enter / Esc / klikkaus sulkee.

**Valintalistat (`scripts/ui.gd` `pick_key`, `choice_text`, `mark`):** kaikki listat toimivat samoin: ↑ / W / ← / A edellinen, ↓ / S / → / D seuraava (kiertää), **1–9 valitsee ja vahvistaa heti**, E vahvistaa korostetun rivin, klikkaus vahvistaa, F / Esc poistuu. Korostettu rivi näkyy muodossa "> 1. teksti" ja oranssilla taustalla. Näin toimivat Afrikan tähti, Muistatko kun, lautapelivalikko, karaoken kappalelista sekä baarin tiski, jukeboksi, Sinikka ja seurue. Valintalistoissa ylös/alas-nuolet eivät lopeta peliä.
Tanssi ja karaoke vapauttavat canvas-kerroksensa lopussa (aiemmin tanssin tausta jäi ruudulle), ja R ei vie enää kesken minipelin mökille. Testi: `tools/testit/baaritesti.gd`.

**Tanssilattia (E tanssilattialla, `scripts/tanssi_game.gd`):** eurodance-rytmipeli diskopallon alla, yksin tai Sinikan kanssa (Sinikan kanssa tulos paranee 5 prosenttiyksikköä). Neljä askelkaistaa (← ↓ ↑ → eli A S W D tai nuolet): nuolet laskeutuvat osumalinjalle ja painetaan tahtiin. Biisi (138 bpm, Am–F–C–G) syntetisoidaan lennossa: jalkabasari, klappi tahdeilla 2 ja 4, ylätahdin hattu, pumppaava basso ja kertosäkeessä 16-osa-arpeggio. Osumat kasvattavat putkea ja kerrointa (×1,0 → ×1,6), huti ja väärä askel katkaisevat putken, ja humala nykii ajoitusta. 88 askelta, kesto n. 40 s; Esc / F lopettaa kesken. Pelaajan hahmo tanssii (Dance-animaatio) osumien aikana. Tulos vähintään 35 % kuittaa lauantain tarinatehtävän "tanssi". Testi: `tools/testit/tanssitesti.gd` (täydellinen tanssi, hudit, putken katkeaminen).

**Striptease ja tankotanssi lavalla (`scripts/striptease.gd`, baari.gd tilat `esitys` ja `show`):** lavan oikeassa
etukulmassa E aloittaa oman esityksen, ja Sinikan valikosta "Pyydä esiintymään lavalle" Sinikka esiintyy (pelaaja katsoo
yleisön joukosta). Mallina Normipäivä-Vaalan Titty Twister: lavalla kiiltävä musta pinta, valonauha etureunassa,
metallitanko lattiasta kattoon, verhot, neonputket, kyltit "SHOW 22.00" ja "EI KOSKETA ESIINTYJÄÄ" ja esityksen ajan
sykkivät värivalot; salissa tumma katto, joka näkyy vain alhaalta (yläkamera näkee sisään). 13 liikettä: tankoliikkeet
(kävely tangon ympäri, keinahdus, tuulimylly, kiipeäminen ja palomiehen liuku, ilmassa jalat saksiotteessa;
tanko_game.gd:n otteet) ja lavan etuosassa lanteiden keinunta, hiusten heilautus, yläosa auki selän takaa, yläosan
pyöritys ja heitto yleisöön, housut alas kumartuen ja housujen heitto, shimmy ja loppuposeeraus. Housujen alla on stringi
(`scripts/stringi.gd`, Normipäivä-Vaalan amatoori_asu.gd:n munakuppistringi: leikataan vartalon verkosta, luupainot
vartalosta, miehillä pussi, naisilla ilman; iho painetaan alla sisään ja palautetaan lopuksi), joka jää päälle; lopuksi
vaatteet takaisin (`character.gd set_top_visible`, `set_pants_visible`). Kamera rajataan mittaamalla niin, että tanko ja
tanssija täyttävät ruudun, ja se tärähtää, kun ote lipsuu. Omassa esityksessä ennen jokaista liikettä on rytmipalkki
tahtiviivoineen: E, välilyönti tai klikkaus, kun merkki on vihreällä (alue kapenee, humala heiluttaa merkkiä). Osuma tuo
seteleitä, jotka lentävät lavalle (pelimerkeiksi pajatsoon ja hedelmäpeliin); ohi: ote lipsuu, kolmannella kerralla
kaadut lavalle. Seurue ja Sinikka huutelevat kuplina. J ohje, Esc / F lopettaa (setelit puoliksi). Testi:
`tools/testit/stripteasetesti.gd` (kuvat: ilman `--headless`, perään `-- <kansio>`).

**Ruoka ja kahvi:** Jukan pannukahvi tarjoillaan sisällä alamökin keittiön sivutasolta (E juo kupin, ei tarvitse istua).
Markon pyttipannu tarjoillaan ulos etuterassin tarjoilupöydälle (`scripts/tarjoilupoyta.gd`), josta sitä syödään (Q); tietokoneen Marko
tekee klo 12 aamupalaksi pyttipannun ja klo 20 pihvit grillikatoksen kaasugrillillä, ja pelaaja-Marko paistaa ja grillaa ne itse
(`scripts/grilli.gd`; vain Marko saa grillata). Kahvista kiitellään Barista Saloselle ja ruoasta Michelin Markolle.

Mökin pihalla odottaa tummanvihreä Volvo 240 farmari (`scripts/auto.gd`; kori Normipäivän tarkemmista autoista
`scripts/vehicles.gd`: maalipinta, lasit, pilarit, sisusta, valot, vanteet ja rekisterikilvet), joka kiihtyy tiellä 80 km/h:hon (0–80 n. 8 s; ohjaus tarkentuu vauhdissa, näkökenttä laajenee). Soratiet ovat leveämpiä ja
kuperia (ojan puoleiset luiskat). E rattiin, porukka tulee kyytiin. W/S kaasu ja jarru, A/D ohjaa,
välilyönti käsijarru, H torvi, V kuljettajan näkymä, **G automaattiajo** reitin päähän (n. 850 m, Äpätintietä pitkin), E ulos.
Humalassa saa ajaa, mutta ajaminen vaikeutuu koko ajan (auto vaeltaa, ohjaus yli- ja alikorjaa, kovassa humalassa ohjaus kääntyy väärin päin; automaattiajokin heiluu). Äpätintien suoralle osuudelle on tehty soratien kumpareita, joiden yli kovaa ajettaessa auto lentää. Moninpelissä yksi nousee rattiin ja muut pelaajat sekä tietokoneen hahmot imetään kyytiin; chat (Enter) ja äänilinkki (mikki) toimivat ajon ajan, ja kuplat näkyvät auton päällä; kuski lähettää auton tilan (auto, auto_s) ja kaikki nousevat ulos, kun hän pysäyttää. Testit: `tools/testit/autotesti.gd`, `ajotesti.gd` (käsiajo näppäimillä) ja `automoninpeli.gd`.

## Moninpeli

Maine on jokaisella pelaajalla oma, mutta yhden häviö riittää: kun jonkun maine laskee nollaan, kaikkien koneiden peli
päättyy häviöön ja koko porukka lähtee kotiin (viesti `tappio`, loppukortissa kenen maine meni; `tarina.gd _lose`).

Valikosta **Moninpeli → Luo uusi peli** avaa huoneen ja näyttää sen nelikirjaimisen koodin; kaverit liittyvät
koodilla (**Liity peliin**), selaimessa tai työpöytäversiossa. Kukin valitsee oman mökkiläisensä, ja vapaita
hahmoja ohjaa huoneen luojan (hostin) tietokone. Host pitää myös kelloa; T kelaa aikaa kaikilta. Jos host
lähtee, seuraava pelaaja jatkaa hostina. Keskusteluviestit (Enter) näkyvät kaikille puhekuplina ja
keskusteluhistoriassa. Tietokoneen hahmojen puheet (esimerkiksi klo 16
päikkärikutsu ja Jukan kahvihuuto) näkyvät myös kaikilla: hostin tietokone lähettää ne muille.

**Puhe:** käsikirjoitetut puhekuplat kuuluvat valmiiksi nauhoitettuina (ks. Nauhoitetut puheet; asetukset → Ääni → Puhe ja Puhe-voimakkuus). Puhe-voimakkuuden oletus on 80 %, ja kaukana olevan puhe kuuluu vain hieman hiljempaa. Taustaäänet ja efektit ovat kiinteästi 4 dB asetusta hiljempana (Settings.BUS_TRIM), jotta puhe erottuu. Tutkimusmatkalla alun huudot kuuluvat ennen Vangelista, soudun aikana ei puhuta ääneen, ja perillä "Maata näkyvissä!" ja sen jälkeiset puheet kuuluvat taas. Pelaajien kirjoittamat viestit näkyvät vain tekstinä.

**Äänilinkki:** moninpelissä kaikki kuulevat toistensa mikin kuin palaverissa, kaikki yhtä kovaa
(`scripts/aanilinkki.gd`, selaimessa `scripts/aanilinkki.js`). Mikki on auki liityttäessä, ja **N** mykistää
ja avaa. Oikeassa yläkulmassa näkyy, kuka puhuu ja kuka on mykistänyt itsensä. Asetukset → Ääni: mikrofonin saa
kokonaan pois (Äänilinkki: mikrofoni), ja muiden puheen voimakkuutta voi säätää. Puhe lähtee vain, kun mikissä on
ääntä: 16 kHz mono, IMA ADPCM (n. 8 kt/s puhujaa kohden) välityspalvelimen kautta, joten selain ja
työpöytäversio kuulevat toisensa. Selaimessa on kaiunpoisto ja kohinanvaimennus; työpöytäversiossa niitä ei ole,
joten kuulokkeet ovat suositeltavat. Testit: `tools/testit/aanilinkkitesti.gd` (pakkaus, bitilleen sama kuin
selaimessa, kynnys, mykistys, toisto), `node tools/testit/aanilinkki_js.mjs` ja kahden koneen
`tools/testit/moninpelitesti.gd`.

Välityspalvelin on `server/`-hakemistossa: Cloudflare Worker ja yksi Durable Object per huone
(`wss://norpat.santtu-seppane.workers.dev/huone/<KOODI>`). Pelaajat lähettävät ohjaamiensa hahmojen ja
kumiveneen tilan 12 kertaa sekunnissa (`scripts/moninpeli.gd`, `scripts/net.gd`); maailma rakennetaan
jokaisella koneella itse.

```sh
cd server && npm install
npx wrangler dev        # paikallinen palvelin, peliin: godot --path . -- --palvelin=ws://localhost:8787
npx wrangler deploy     # julkaisu Cloudflareen
node test.mjs           # protokollatesti (NORPAT_URL=wss://.../huone/X tuotantoa vastaan)
```

Kahden koneen testi: `tools/testit/moninpelitesti.gd` (ohjeet tiedoston alussa).

## Mökki

**Ylämökki sisältä (`scripts/paikkarit.gd`, `mokki.gd _cabin`):** ylämökkiin kävellään sisään metsän puoleisesta
ovesta (ovi auki sisäänpäin, seinät törmäävät, katto piiloutuu kameran tieltä kuten alamökissä). Sisällä on parisänky,
vuodesohva, yöpöytä ja vaatekaappi oven vasemmalla puolella. Vaatekaapilla E (tai Q) pukee tai riisuu, ja sängyn
vieressä E vie päikkäreille (klo 15–18) tai yöunille (klo 0–5). Välianimaatio kuvataan samasta huoneesta, ja
herätään sängyn vierestä. Testi: `tools/testit/ylamokkitesti.gd` (kuvat ilman `--headless`, perään `-- <kansio>`).

Aloituspaikan mökkipiha on mallinnettu valokuvista ja maastotietokannan pohjapiirroksista (`scripts/mokki.gd`):
rantasauna eli alamökki (kuisti, piippu, lyhdyt, halkovaja), iso terassi grillikatoksineen ja telttoineen (pöytä
penkkeineen teltan keskellä, teltta saunan katon ulkopuolella),
etuterassi, kelluva laituri tikkaineen, kulku saunan takaa, pitkospuut ja huussi rinteen reunassa, ylämökki törmän
päällä (harja kohtisuoraan järveä kohti, ovi metsän puoleisessa päädyssä, aurinkopaneelit, antenni, säleikkö,
kaiteeton terassi ja oven edessä tasanne portaineen) ja jyrkät portaat (38°, 22 askelmaa) törmään. Terassin kohdalta maastoa kaivetaan, ja kaivannon
reunat peitetään alkuperäisen maanpinnan mukaisella kivimuurilla ja sammalella. Rannassa on keltainen
kumivene (1,9 × 1,0 m, 27 cm putki), jolla voi soutaa: pohja on vedenpinnan yläpuolella, ja soutaja istuu
poikittaisella puhallettavalla istuimella jalat pohjalla perää kohti. Kapeassa veneessä airojen kädensijat
kohtaavat keskellä, ja vartalo kurottaa ja nojaa soutuvedon mukana.

Päikkärit nukutaan ylämökissä klo 15-18; muulloin sängyn vieressä kerrotaan, milloin päikkärit ovat. Kello neljän
aikoihin porukka alkaa jutella, että nyt päikkäreille, ja lähtee ylämökkiin nukkumaan noin tunniksi; pelaajalle
tulee ilmoitus. Ylämökin sängyn vieressä E vie nukkumaan: välianimaatiossa mökin sisältä porukan omat hahmot (Santtu, Marko
ja Jaakko) nukkuvat sängyissään selällään peittojen alla kuorsaten (`scripts/paikkarit.gd`), ja herätessä kunto on
täynnä ja humala laskenut. Jukka ei nuku päikkäreitä, vaan keittää sillä aikaa kahvit alamökin liedellä ja huutaa
päikkärien jälkeen porukan kahville: kupit ovat keittiön pöydässä.

Porukka (`scripts/porukka.gd`, `scripts/ai.gd`): tietokoneen ohjaamat hahmot istuvat pöydän ääressä ja
juttelevat, grillaavat, käyvät saunassa ja uimassa, nukkuvat päikkärit ylämökissä (paitsi Jukka, joka keittää
kahvit) ja käyvät huussissa, ja kerääntyvät laiturille ja etuterassille katsomaan auringonlaskua.

Aurinko (`scripts/sun.gd`) lasketaan NOAA:n algoritmilla aloituspaikalle pelin päivämäärän ja kellonajan
mukaan (Suomen aika, kesäaika huomioiden), ilmakehän taittuminen mukana. Pelivuorokausi kestää 24 minuuttia ja
päivä vaihtuu keskiyöllä, joten aurinko laskee joka ilta oikeaan aikaan oikeaan suuntaan. Esimerkiksi 7.7.
aurinko koskettaa horisonttia klo 23.24 suunnassa 334° (luode-pohjoinen), kuten saman illan valokuvassa.
Auringonpaiste on mallinnettu ohuella tilavuususvalla (keski- ja korkea grafiikka, Forward+): latvusten välistä
paistava aurinko näkyy ilmassa valokiiloina, ja ilta-aurinko hehkuu kultaisena.

Metsä on harvennettu puoleen laserkeilauksen puustosta jo datassa (`tools/kartta/bake.py`, muunnos vanhasta datasta `tools/kartta/puut_v3.py`), joten harvennetut puut eivät kuormita piirtoa. Soratiet (Äpätintie)
on piirretty omalla varjostimella (`shaders/road.gdshader`): harmaanruskeaa mursketta ja pikkukiviä
kohokuvioineen, renkaiden tiivistämät tummemmat urat, kupera ajorata ja ruohoiset pientareet; ajourilla
ruohokaista urien välissä.

Puiden piirto (`scripts/trees.gd`): kaukotaso 512 m, keskitaso 128 m ja korttilatvukset (kuusella kaksi tarkkuutta, 40 m:n rajalla) 32 m lohkoina, jotta moottori jättää kaukaiset lohkot kokonaan piirtämättä; rungot törmäävät vain pelaajan 12 metrin sisällä olevien puiden osalta 48 sylinterin poolista. Testi: `tools/testit/puutesti.gd`.

## Kartta

Kävelyalue on 2 × 2 km aloituspaikan ympärillä (tarkka maasto, 2 m ruutu). Sen ympärillä näkyy 10 × 10 km
kaukomaasto (16 m ruutu, metsä mukana), ja järvenselkä jatkuu horisonttiin.

| Mitä | Lähde |
|---|---|
| Maanpinnan korkeus | MML korkeusmalli 2 m (lehdet Q4444F, Q4444H, R4333E, R4333G) |
| Järvet, lammet, suot, hietikot, kalliot, pellot, hakkuuaukeat, kivet, vesikivet, matalikot, tervahaudat, linjataulut, tiet, polut, rakennukset tyyppeineen, paikannimet | MML maastotietokanta (Q4444R, R4333R) |
| Puiden paikat, pituudet ja latvusten leveydet, rakennusten korkeudet | MML laserkeilaus 2011 (Q4444F4, Q4444H2, R4333E3, R4333G1) |
| Puulajit (mänty, kuusi, koivu, haapa ja muut lehtipuut) sekä metsä laseralueen ulkopuolella | Luke, monilähteinen VMI 2023 (16 m) |
| Veneenlaskupaikat | OpenStreetMap |

Valtapuut ovat laserkeilauksen latvusmallin paikallisia maksimeja. Vuoden 2011 keilaus (n. 0,5 pistettä/m²)
erottaa vain valtapuut, joten latvuston aukkoihin on lisätty puita vain sinne, missä laser näki latvustoa,
latvusmallin pituuksilla. Lajit arvotaan kunkin 16 m solun VMI-tilavuusosuuksista.

Oulujärven pinta on 122,81 m (N2000) korkeusmallin tasoitetusta vedenpinnasta, ja pelin korkeudet ovat metrejä
järven pinnasta. Järven pohjan muoto on arvio: syvyysaineistoa ei ole avoimena (MML poisti syvyyskäyrät
avoimesta datasta 2012, eikä Traficomin syvyysalueita ole avoimessa rajapinnassa). Pohja syvenee rannasta
poispäin, ja maastotietokannan matalikot ja vesikivet ovat mukana.

Data tehdään uudelleen komennolla `tools/kartta/bake.py` (ks. [tools/kartta/LUEMINUT.md](tools/kartta/LUEMINUT.md)).

## Rakenne

| Tiedosto | Tehtävä |
|---|---|
| `scripts/main.gd` | pelin juuri: ympäristö, maailma, pelaaja, HUD, kartta, valikot |
| `scripts/world.gd` | maasto, vesi, tiet, rakennukset ja pienkohteet kartta-aineistosta |
| `scripts/terrain.gd` | korkeudet ja pintaluokat (`h(x, z)`, `surface(x, z)`) |
| `scripts/trees.gd` | metsä: kolme tarkkuustasoa, paikat varjostimessa datatekstuurista, rungot törmäävät |
| `scripts/on_foot.gd` | pelaaja: kävely, juoksu, hyppy, kahlaus ja uinti |
| `scripts/minimap.gd`, `scripts/map_view.gd`, `scripts/compass.gd` | tutka, kartta (M) ja kompassi |
| `scripts/ambience.gd` | ympäristöäänet maaston mukaan |
| `scripts/character.gd`, `looks.gd`, `cam_ctl.gd`, `settings.gd`, `menu.gd`, `audio.gd`, `touch_controls.gd`, `build.gd`, `foliage.gd` | Normipäivästä: hahmot, kamera, asetukset, valikot, äänet, kosketusohjaimet, apurit |
| `tools/kartta/bake.py` | kartta-aineisto → `assets/map/` |
| `scripts/mokki.gd`, `shaders/mokki.gdshader` | mökkipiha: rakennukset, terassit, portaat, laituri, maaston kaivu, reittipisteet |
| `scripts/sun.gd`, `shaders/sky.gdshader` | aurinko ja kello, taivas, iltarusko ja tähdet |
| `scripts/kumivene.gd` | kumivene ja soutaminen |
| `scripts/tutkimusmatka.gd`, `scripts/retkimusiikki.gd` | tutkimusmatka kumiveneellä viinakätkölle porukka vanavedessä; Chariots of Fire -pätkä ja valmiiksi laskettu generoitu silmukka |
| `scripts/ranta.gd` | hiekkaranta ja viinakätkö rannan rinteessä |
| `scripts/kahvi.gd`, `scripts/mustikat.gd` | Jukan aamukahvit liedellä; mustikkamättäät, jotka pidentävät virtsauskaarta |
| `scripts/pallopeli.gd`, `scripts/rantatennis.gd`, `scripts/majavapallo.gd`, `scripts/heittopeli.gd`, `scripts/amerikanpallo.gd`, `scripts/frisbee.gd`, `scripts/pelivalinta.gd` | yhteiset pallopelit: pohja (osallistujat, moninpeli, lentorata, tekoäly, ennätys), rantatennis ja majavapallo ylämökin edessä, heittopelit vedessä (kiinniotto, suunta- ja voimamittari) ja pelin valinta |
| `scripts/mpfb_rig.gd`, `scripts/lukko.gd`, `scripts/parta.gd`, `shaders/mpfb_*.gdshader` | Normipäivä-Vaalan MPFB-hahmot (rungot, lisäosat, karvoitus) ja sänkiparta ihoon |
| `scripts/paikkarit.gd` | päikkäreiden välianimaatio: porukka nukkumassa ylämökissä |
| `scripts/wc_game.gd`, `scripts/rinnepissa.gd` | huussin minipeli ja rinteeseen virtsaaminen |
| `scripts/porukka.gd`, `scripts/ai.gd` | hahmot ja tietokoneen ohjaus |
| `tools/testit/savutesti.gd`, `kuvat.gd` | savutesti (headless) ja kuvakaappaukset |
| `tools/testit/mokkitesti.gd`, `mokki_kuvat.gd` | mökin testi (`--headless --fixed-fps 60`) ja kuvakaappaukset valokuvien kuvakulmista |
| `tools/testit/merkkitesti.gd` | tekstien merkit löytyvät pelin fonteista; puuttuvat piirretään varafonttiin `tools/merkkifontti.py`:llä (`--headless`) |
| `tools/testit/reittitesti.gd` | tietokoneen hahmojen reittivälit terassilla eivät kulje kaiteiden tai tolppien läpi (`--headless --fixed-fps 60`) |
| `tools/testit/porrastesti.gd` | kaikki mökin portaat ylös ja alas kävellen ilman hyppyä (`--headless --fixed-fps 60`) |

## Testien ajo

`tools/testit/kaikki.sh` ajaa kaikki toiminnalliset testit (headless) aikarajalla, kolme kerrallaan, ja tiivistää
tulokset (vika = poistumiskoodi, `VIKA`-rivi tai `SCRIPT ERROR`; lokit `/tmp/norpat_testit`). `--lapipeli` lisää
läpipelin kaikilla hahmoilla ja tavoilla (`lapipeli.gd`: voitto, laiska, haviö), `--moninpeli` käynnistää paikallisen
välityspalvelimen ja ajaa moninpelitestit kahdella roolilla (moninpelitesteillä on oma aikaraja, eivätkä ne jää odottamaan
ilman palvelinta). Kuvatestit (`*_kuvat.gd`) ajetaan erikseen ilman `--headless`; saapumiskohtaus `--fixed-fps 30`:llä.
Tekoälyn arvonnat voi kiinnittää ympäristömuuttujalla `NORPAT_SIEMEN=<n>` vian toistamiseksi.

## Tekijänoikeudet

- Korkeusmalli, maastotietokanta ja laserkeilausaineisto © Maanmittauslaitos (CC BY 4.0)
- MVMI-kartta-aineisto 2023 © Luonnonvarakeskus (CC BY 4.0)
- © OpenStreetMap-tekijät (ODbL)
- Hahmot MakeHuman/MPFB 2 ja animaatiot Quaternius Universal Animation Library (CC0, ks. `assets/characters/mpfb/LICENSE.txt`); äänet: OpenGameArt ja Kenney (CC0), ks. `assets/sounds/LICENSE.md`


## Kasvot

`scripts/ilmeet.gd` ja `katse.gd` (Normipäivä-Vaalasta, MakeHumanin ilmeyksiköt CC0, `assets/characters/mpfb/ilmeet.bin`): mökkiläiset räpyttävät,
katsovat puhujaa tai lähintä hahmoa ja puhuvat suu liikkuen, ja ilme tulee repliikistä. Kasvot rakennetaan, kun kamera on alle 9 m
päässä. Koodista `hahmo.express("nauru", 3.0)` ja `hahmo.mood = "nukkuu"`. Selaimessa vain laadulla Keski tai Korkea.

## Maasto

Metsänpohja, levypuut, aluskasvit ja lohkareet ovat kranaatinheitin-pelistä (omat tekstuurit `assets/maasto/`, tuontiasetukset versionhallinnassa):
karike ja sammal korkeuden mukaan (`shaders/terrain.gdshader`), keskimatkan puut kuvina ristikkäisillä levyillä (`shaders/tree_levy.gdshader`),
heinä, varvut, kanerva ja saniaiset pelaajan ympärillä (`scripts/aluskasvit.gd`). Puut eivät kaadu.

## Kartta ja suorituskyky

Kartta (M) ja tutka näyttävät kiinnostavat kohteet (`scripts/kohteet.gd`): mökki, Happy Beach ja ravintola, laituri, kätköt (myös omat),
rantatennis ja heittelypaikka, hiekkaranta, huussi, grillikatos, tarjoilupöytä, mustikat, auto, vene ja porukka sekä ajoreitti
Happy Beachille ja tutkimusmatkan soutureitti; selite oikeassa alakulmassa. Käynnistystä on nopeutettu Normipäivä-pelin tapaan:
tiet lasketaan kerran ja tallennetaan levyvälimuistiin (`scripts/mesh_bundle.gd`, `user://cache`; avain riippuu teistä ja maastosta),
primitiivimeshit (laatikko, sylinteri, pallo) jaetaan, järjestelmäfontit ovat välimuistissa ja isot tekstit rasteroidaan pienellä
fonttikoolla. Käynnistys ~3,7 s -> ~1,9 s (headless), ja teiden ensimmäinen laskenta 1,9 s -> 0,2 s; vaiheiden kestot: `godot --path . -- --ajastus`
(selaimessa `console.table(norpatLataus)`). Äänitteet ladataan ensimmäisellä käyttökerralla (`audio.gd`).

**Selainversion paketit:** ennen peliä ladataan vain `index.pck` (n. 27 Mt). Tunnusmusiikki (`musiikki.pck`, 4 Mt), nauhoitetut puheet
(`puhe.pck`, n. 14 Mt; sitä ennen repliikit näkyvät vain kuplina) ja Happy Beachin väen rungot (`lisa.pck`, 27 Mt) tulevat taustalla tässä järjestyksessä (`scripts/lisapaketti.gd`, `tools/lisapaketti.gd`); valikon musiikki
alkaa, kun paketti on tullut. Karttadata pyöristetään ennen pakkausta (korkeudet 1/128 m, puut 1/32 m, `tools/pakkaa_kartta.gd`),
ja käyttämättömät äänet jätetään paketista pois (`export_presets.cfg`).

**Selaimessa sujuvuus menee grafiikan edelle** (`Settings.kevyt()`): oletuksena matala laatu, 1,6 km:n näkyvyys, kuva enintään ikkunan pisteinä
(ei Retina-tarkkuudella), kevyt vesi (`lake_kevyt.gdshader`), lyhyemmät tarkat latvukset ja huonevalot ilman varjoja. Jos ruudunpäivitys jää alle
40:n, tarkkuus laskee askelittain ja lopuksi varjot jäävät pois (asetus "Säädä grafiikka automaattisesti sujuvaksi"). Lavasteet yhdistetään
yhdeksi verkoksi (`B.merge`). Työpöydällä kokeillaan: `godot --path . --rendering-method gl_compatibility -- --selain`. Tämä piirto laskee
värit sRGB-avaruudessa, joten lineaariset vakiot muunnetaan varjostimissa (`shaders/varit.gdshaderinc`), eikä MultiMeshissä ole verteksiväriä.

## Nuotio, tarinat ja sytytys
- **Nuotio on aluksi sammunut:** halot halkovajasta syliin, sitten E nuotiolla käynnistää sytytysminipelin (`sytytys_game.gd`, ulkoversio ilman peltiä). Ennen sytytystä makkaraa ei paisteta eikä tarinoita kerrota. Tuli palaa noin 4 min per halko.
- **Tarinat (Q nuotiolla)** kerrotaan vain auringonlaskun aikaan (aurinko matalalla lännessä). Ensimmäinen tarina alkaa heti, ja seuraava alkaa itsestään vastauksen jälkeen (E ohittaa odotuksen).
- **Sauna:** lauteille ei pääse, ennen kuin kiuas on lämmin (55 °C); kylmä kiuas sytytetään saunan sytytysminipelillä.

## Nauhoitetut puheet (ei puhesynteesiä pelissä)
- Peli ei syntetisoi puhetta ajon aikana. Käsikirjoitetut repliikit (tietokoneen hahmojen jutut, nuotiotarinat, lopun kohtaukset, keskiyön oodin sanat, työpuhelu ja vaimon puhelu) on tehty valmiiksi tiedostoihin `assets/puhe/<ääni>_<tiiviste>.ogg`. `scripts/puhe.gd` soittaa ne; `scripts/chat.gd` valitsee hahmon äänen. Lauseet on näytelty puhemallilla [VoxCPM2](https://huggingface.co/openbmb/VoxCPM2) (OpenBMB, Apache 2.0): ne ovat koneella tuotettua puhetta. Malliäänet (`tools/puhe/malliaanet/`) on tehty samalla mallilla sanallisesta kuvauksesta, eivätkä ne jäljittele ketään oikeaa ihmistä. Laulujen yksittäiset sanat on tehty macOS:n `say`-komennolla.
- Pelaajien itse kirjoittamat viestit (chat) ja nauhoittamattomat rivit (esim. trivian vastaukset ja "Muistatko kun <tarina>") näkyvät vain tekstinä.
- Äänet: Santtu, Marko, Jaakko ja Jukka sekä puhelujen **esimies** (nalkuttava miesääni) ja **vaimo** (nalkuttava naisääni). Santun ja vaimon malliäänet ovat Normipäivä Vaalassa -pelistä, muiden kuvaukset ovat tiedostossa `tools/puhe/nauhoita.py` (`ROLES`). Yksittäisten sanojen `say`-äänet: Eddy, Rocko, Reed ja Grandpa. Työpuhelussa esimiehen ääni soi vastattaessa (vastaajaviestinä hiljaa, jos ei vastata) ja vaimon ääni heti puhelun tullessa.
- Oodi: jokainen sana on nauhoitettu jokaisella mökkiläisen äänellä ja soitetaan sävelen korkeudella (näytteen toistonopeus).
- Uudet repliikit: lisää rivi pelin vakioon (`scripts/puhe_lauseet.gd` listaa vakiot) ja aja `~/voxcpm/bin/python tools/puhe/nauhoita.py` (vain puuttuvat tehdään, `--kaikki` kaikki uudelleen, `--vain esimies` vain yhden äänen; asennusohje tiedoston alussa), sitten `godot --headless --path . --import`. Vaatii macOS:n, ffmpegin ja oggencin (`brew install vorbis-tools`). Editorissa nauhoittamattomat rivit kirjataan tiedostoon `user://puhe_puuttuu.txt`. Testi: `tools/testit/puhetesti.gd`.
