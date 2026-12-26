#!/usr/bin/env python3
"""Tekee pienen varafontin merkeistä, jotka puuttuvat Godotin oletusfontista (assets/fonts/merkit.ttf).

Työpöydällä käyttöjärjestelmän fontit paikkaavat puuttuvat merkit, mutta selaimessa ne näkyisivät laatikkoina.
Muodot on piirretty tässä monikulmioina (yksikkö 1000/em), joten ulkoisia fontteja ei tarvita.
Käyttö pelin juuresta: python3 tools/merkkifontti.py && godot --headless --path . --import
Uuden merkin voi lisätä sanakirjaan MERKIT. Testi: tools/testit/merkkitesti.gd.
"""
import math
import struct

EM = 1000


def kierto(p, a, cx=400, cy=350):
    c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in p]


def kaari(cx, cy, r, a0, a1, n=20, ry=None):
    ry = r if ry is None else ry
    return [(cx + r * math.cos(a0 + (a1 - a0) * k / n), cy + ry * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


NUOLI = [(60, 300), (430, 300), (430, 130), (740, 350), (430, 570), (430, 400), (60, 400)]
KOLMIO = [(120, 60), (700, 350), (120, 640)]
PIENI = [(150, 130), (560, 350), (150, 570)]
TAHTI = [(400 + (390 if k % 2 == 0 else 160) * math.sin(k * math.pi / 5), 340 + (390 if k % 2 == 0 else 160) * math.cos(k * math.pi / 5)) for k in range(10)]
SYDAN = [(400 + 23 * 16 * math.sin(t) ** 3, 370 + 23 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)))
         for t in (2 * math.pi * k / 48 for k in range(48))]
PISARA = [(400, 760)] + kaari(400, 270, 230, math.radians(25), math.radians(-205), 32)
RISTI = [kaari(400, 520, 165, 0, 2 * math.pi), kaari(230, 270, 165, 0, 2 * math.pi), kaari(570, 270, 165, 0, 2 * math.pi),
         [(360, 330), (440, 330), (450, 150), (530, 0), (270, 0), (350, 150)]]
NUOTTI = [kierto(kaari(290, 90, 150, 0, 2 * math.pi, ry=105), 0.35, 290, 90),
          [(375, 90), (430, 90), (430, 560), (640, 430), (650, 520), (430, 760), (375, 760)]]

MERKIT = {
    "→": [NUOLI], "↑": [kierto(NUOLI, math.pi / 2)], "←": [kierto(NUOLI, math.pi)], "↓": [kierto(NUOLI, -math.pi / 2)],
    "▶": [KOLMIO], "◀": [kierto(KOLMIO, math.pi)], "▸": [PIENI], "★": [TAHTI], "♥": [SYDAN], "💧": [PISARA], "♣": RISTI, "♪": NUOTTI,
    "✓": [[(70, 340), (150, 420), (310, 250), (660, 660), (740, 590), (315, 90)]],
}


def ala(p):
    return sum(x0 * y1 - x1 * y0 for (x0, y0), (x1, y1) in zip(p, p[1:] + p[:1]))


def glyf(contours):
    """Yksinkertainen TrueType-merkki: pisteet käyrällä, ääriviivat myötäpäivään."""
    if not contours:
        return b""
    cs = []
    for c in contours:
        p = [(round(x), round(y)) for x, y in c]
        p = [a for i, a in enumerate(p) if a != p[i - 1]]
        cs.append(p[::-1] if ala(p) > 0 else p)
    xs = [x for c in cs for x, _ in c]
    ys = [y for c in cs for _, y in c]
    out = struct.pack(">hhhhh", len(cs), min(xs), min(ys), max(xs), max(ys))
    n = -1
    for c in cs:
        n += len(c)
        out += struct.pack(">H", n)
    out += struct.pack(">H", 0) + b"\x01" * (n + 1)
    for k in (0, 1):
        prev = 0
        for c in cs:
            for q in c:
                out += struct.pack(">h", q[k] - prev)
                prev = q[k]
    return out + b"\0" * (-len(out) % 4)


def main():
    chars = sorted(MERKIT, key=ord)
    glyphs = [glyf([[(100, 0), (100, 700), (600, 700), (600, 0)]])] + [glyf(MERKIT[c]) for c in chars]
    loca, data = [0], b""
    for g in glyphs:
        data += g
        loca.append(len(data))
    ng = len(glyphs)
    groups = b"".join(struct.pack(">III", ord(c), ord(c), i + 1) for i, c in enumerate(chars))
    sub = struct.pack(">HHIII", 12, 0, 16 + len(groups), 0, len(chars)) + groups
    nimet = {1: "Norpat Merkit", 2: "Regular", 4: "Norpat Merkit", 6: "NorpatMerkit"}
    recs, strs = b"", b""
    for i, s in nimet.items():
        e = s.encode("utf-16-be")
        recs += struct.pack(">HHHHHH", 3, 1, 0x409, i, len(e), len(strs))
        strs += e
    t = {
        b"cmap": struct.pack(">HHHHI", 0, 1, 3, 10, 12) + sub,
        b"glyf": data,
        b"head": struct.pack(">IIIIHHQQhhhhHHhhh", 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, EM, 0, 0, 0, -100, 800, 800, 0, 8, 2, 1, 0),
        b"hhea": struct.pack(">IhhhHhhhhhhhhhhhH", 0x10000, 800, -200, 0, 800, 0, 0, 800, 1, 0, 0, 0, 0, 0, 0, 0, ng),
        b"hmtx": struct.pack(">Hh", 800, 0) * ng,
        b"loca": b"".join(struct.pack(">I", o) for o in loca),
        b"maxp": struct.pack(">IHHHHHHHHHHHHHH", 0x10000, ng, 200, 8, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
        b"name": struct.pack(">HHH", 0, len(nimet), 6 + 12 * len(nimet)) + recs + strs,
        b"post": struct.pack(">IIhhIIIII", 0x30000, 0, -100, 50, 0, 0, 0, 0, 0),
        b"OS/2": struct.pack(">HhHHHhhhhhhhhhhh10sIIII4sHHHhhhHHII", 4, 800, 400, 5, 0, 600, 600, 0, 100, 600, 600, 0, 400, 50, 250, 0, b"\0" * 10,
                             0, 0, 0, 0, b"NRPT", 0x40, 0x2190, 0xFFFF, 800, -200, 0, 800, 200, 0, 0) + struct.pack(">hhHHH", 500, 700, 0, 32, 1),
    }

    def summa(b):
        b += b"\0" * (-len(b) % 4)
        return sum(struct.unpack(">%dI" % (len(b) // 4), b)) & 0xFFFFFFFF

    tags = sorted(t)
    k = int(math.log2(len(tags)))
    out = struct.pack(">IHHHH", 0x10000, len(tags), 16 << k, k, (len(tags) - (1 << k)) * 16)
    off, body = 12 + 16 * len(tags), b""
    for tag in tags:
        out += tag + struct.pack(">III", summa(t[tag]), off + len(body), len(t[tag]))
        body += t[tag] + b"\0" * (-len(t[tag]) % 4)
    font = bytearray(out + body)
    i = font.index(struct.pack(">I", 0x5F0F3CF5)) - 4
    font[i:i + 4] = struct.pack(">I", (0xB1B0AFBA - summa(bytes(font))) & 0xFFFFFFFF)
    with open("assets/fonts/merkit.ttf", "wb") as f:
        f.write(font)
    print("assets/fonts/merkit.ttf: %d merkkiä, %d tavua" % (len(chars), len(font)))


if __name__ == "__main__":
    main()
