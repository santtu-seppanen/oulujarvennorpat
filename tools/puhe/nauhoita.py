#!/usr/bin/env python3
"""Nauhoittaa pelin käsikirjoitetut repliikit (assets/puhe/<ääni>_<tiiviste>.ogg).

Lauseet näytellään puhemallilla VoxCPM2 (Apache 2.0, OpenBMB), sama tapa kuin Normipäivä Vaalassa -pelissä: hahmon ääni
tulee malliäänestä (tools/puhe/malliaanet/), otoista suomen puheentunnistus valitsee selvimmän. Laulujen yksittäiset sanat
tehdään macOS:n `say`-äänellä, koska puhemalli sotkee irralliset sanat.

Asennus (kerran): python3.13 -m venv ~/voxcpm && ~/voxcpm/bin/pip install voxcpm "torch==2.11.*" "torchaudio==2.11.*" soundfile librosa scipy
Käyttö (pelin juuresta):  ~/voxcpm/bin/python tools/puhe/nauhoita.py [--kaikki] [--epaselvat] [--vain ääni ...]
- --epaselvat tekee uudet otot lauseille, joissa virhe on yli 15 %, ja vaihtaa vain paremman.
- valmiit ohitetaan (näytellyt lauseet: tools/puhe/naytellyt.json), joten keskeytynyt ajo jatkuu samalla komennolla.
Tiedoston nimi: ääni + tekstin MD5:n 10 ensimmäistä merkkiä (sama laskenta kuin scripts/puhe.gd key()).
Vaatii: macOS, ffmpeg, oggenc (brew install vorbis-tools) ja godot PATHissa. Lopuksi: godot --headless --path . --import
"""
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "puhe")
FI = "(Finnish (Finland))"

# ääni -> [say-ääni, sanat/min, äänenkorkeus (1 = sellaisenaan), tempo, nalkutus (vibrato-syvyys)]
VOICES = {
    "santtu": ["Eddy " + FI, 185, 1.08, 1.0, 0.0],
    "marko": ["Rocko " + FI, 170, 0.86, 1.0, 0.0],
    "jaakko": ["Reed " + FI, 195, 1.0, 1.0, 0.0],
    "jukka": ["Grandpa " + FI, 175, 0.92, 1.0, 0.0],
    # Nalkuttava mies: nasaali ja kireä (korkeampi), nopea purkaus, hieman värinää.
    "esimies": ["Reed " + FI, 225, 1.1, 1.1, 0.18],
    # Nalkuttava nainen: korkea, terävä ja nopea, enemmän värinää ja loppuun nouseva sävy.
    "vaimo": ["Shelley " + FI, 215, 1.12, 1.12, 0.28],
}


def key(voice, text):
    return "%s_%s" % (voice, hashlib.md5(text.strip().encode("utf-8")).hexdigest()[:10])


def phrases():
    out = subprocess.run(["godot", "--headless", "--path", ROOT, "-s", "tools/puhe/lauseet.gd"],
                         capture_output=True, text=True, cwd=ROOT).stdout
    res = []
    for line in out.splitlines():
        if line.startswith("LAUSE\t"):
            _, voice, text = line.split("\t", 2)
            res.append((voice, text))
    return res


def say(voice, text, path):
    v, wpm, pitch, tempo, nag = VOICES[voice]
    spoken = re.sub(r"[*♥]", "", text).replace("…", "...")
    with tempfile.TemporaryDirectory() as d:
        aiff = os.path.join(d, "a.aiff")
        subprocess.run(["say", "-v", v, "-r", str(wpm), "-o", aiff, spoken], check=True)
        # Korkeus asetrate-suodattimella (nopeus korjataan atempolla), nalkutus vibratolla ja puristuksella.
        sr = 22050
        flt = ["aresample=%d" % sr, "asetrate=%d" % round(sr * pitch), "aresample=%d" % sr, "atempo=%.4f" % (tempo / pitch)]
        if nag > 0:
            flt.append("vibrato=f=6.5:d=%.2f" % nag)
            flt.append("acompressor=threshold=0.05:ratio=6:attack=5:release=80")
        flt.append("silenceremove=start_periods=1:start_threshold=-50dB")
        flt.append("loudnorm=I=-18:TP=-2")
        wav = os.path.join(d, "b.wav")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", aiff, "-ar", str(sr), "-ac", "1", "-af", ",".join(flt), wav], check=True)
        subprocess.run(["oggenc", "-Q", "-q", "-0.5", "-o", path, wav], check=True)  # ffmpegissä ei ole libvorbista


REFS = os.path.join(ROOT, "tools", "puhe", "malliaanet")
DONE = os.path.join(ROOT, "tools", "puhe", "naytellyt.json")  # näytellyt lauseet: tiedosto -> merkkivirheiden osuus
OTOT, RIITTAA = 4, 0.05

# Malliäänen kuvaus (santtu ja vaimo ovat valmiina Normipäivä Vaalassa -pelistä).
ROLES = {
    "marko": "A Finnish man in his forties, very deep resonant bass voice, calm, dry humour, speaking unhurriedly",
    "jaakko": "A Finnish man in his thirties, bright clear tenor voice, lively, quick-witted, cheerful",
    "jukka": "A Finnish man in his sixties, hoarse gravelly baritone, good-natured, slow countryside manner",
    "esimies": "A Finnish man in his forties, high tight nasal voice, fussy office manager, fast and irritable",
}
SAMPLE = "No niin. Tässä sitä taas istutaan, eikä oo kiire mihinkään. Heitä vähän lisää löylyä, niin jutellaan."


def style(voice, text):
    if voice == "esimies":
        return "nagging on the telephone, irritated, scolding, fast"
    if voice == "vaimo":
        return "nagging on the telephone, annoyed, scolding, sharp"
    if "!" in text:
        return "excited, loud, shouting to friends outdoors"
    if "?" in text:
        return "casual curious question to a friend, relaxed"
    return "relaxed casual talk among friends at a summer cottage, natural, warm"


def clean(s):
    return re.sub(r"[^a-zåäö]", "", s.lower())


def cer(a, b):
    d = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        p = d[:]
        d[0] = i
        for j, z in enumerate(b, 1):
            d[j] = min(p[j] + 1, d[j - 1] + 1, p[j - 1] + (x != z))
    return d[-1] / max(1, len(a))


class Engine:
    def __init__(self):
        import torch
        from transformers import Wav2Vec2ForCTC, Wav2Vec2Processor
        from voxcpm import VoxCPM
        asr = "jonatasgrosman/wav2vec2-large-xlsr-53-finnish"
        self.torch = torch
        self.tts = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False, optimize=False)
        self.sr = self.tts.tts_model.sample_rate
        self.proc, self.asr = Wav2Vec2Processor.from_pretrained(asr), Wav2Vec2ForCTC.from_pretrained(asr).eval()

    def speak(self, instr, text, seed, ref=None):
        import numpy as np
        self.torch.manual_seed(seed)
        np.random.seed(seed)
        kw = {"reference_wav_path": ref} if ref else {}
        y = self.tts.generate(text="(%s)%s" % (instr, text), cfg_value=2.0, inference_timesteps=10, **kw)
        return np.asarray(y, dtype=np.float32).squeeze()

    def hear(self, y):
        import librosa
        with self.torch.no_grad():
            x = librosa.resample(y, orig_sr=self.sr, target_sr=16000)
            ids = self.asr(self.proc(x, sampling_rate=16000, return_tensors="pt").input_values).logits.argmax(-1)
        return self.proc.batch_decode(ids)[0]

    def best(self, instr, text, seed, ref):
        """Selvin otto: pienin merkkivirhe, pieni sakko luonnottomasta kestosta."""
        res = []
        for n in range(OTOT):
            y = self.speak(instr, text, seed + n, ref)
            e = cer(clean(text), clean(self.hear(y)))
            length = len(y) / self.sr
            score = e + 0.03 * abs(math.log2(max(0.3, length) / max(1.0, len(clean(text)) / 12.0)))
            res.append((score, e, y))
            if e <= RIITTAA:
                break
        return min(res, key=lambda r: r[0])[1:]


def write_ogg(y, sr, path):
    """Hiljaisuus pois reunoilta (38 dB huipun alla), tason tasaus ja ogg."""
    import numpy as np
    import soundfile as sf
    n = int(0.02 * sr)
    r = np.array([np.sqrt(np.mean(y[i:i + n] ** 2)) for i in range(0, max(1, len(y) - n), n)])
    k = np.nonzero(r > r.max() * 0.0126)[0]
    y = y[max(0, k[0] * n - int(0.04 * sr)):min(len(y), (k[-1] + 1) * n + int(0.14 * sr))].copy()
    f = min(int(0.015 * sr), len(y) // 2)
    y[:f] *= np.linspace(0, 1, f)
    y[-f:] *= np.linspace(1, 0, f)
    with tempfile.TemporaryDirectory() as d:
        a, b = os.path.join(d, "a.wav"), os.path.join(d, "b.wav")
        sf.write(a, y, sr)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", a, "-af", "loudnorm=I=-18:TP=-2", "-ar", "32000", "-ac", "1", b], check=True)
        subprocess.run(["oggenc", "-Q", "-q", "1", "-o", path, b], check=True)


def reference(engine, voice):
    path = os.path.join(REFS, voice + ".flac")
    if not os.path.exists(path):
        import soundfile as sf
        _, y = engine.best(ROLES[voice], SAMPLE, 1000 + len(voice), None)
        sf.write(path, y, engine.sr)
        print("malliääni: %s" % voice, flush=True)
    return path


def main():
    force = "--kaikki" in sys.argv
    redo = "--epaselvat" in sys.argv
    only = sys.argv[sys.argv.index("--vain") + 1:] if "--vain" in sys.argv else None
    os.makedirs(OUT, exist_ok=True)
    done = {} if force or not os.path.exists(DONE) else json.load(open(DONE, encoding="utf-8"))
    acted, words = [], []
    for voice, text in phrases():
        if only and voice not in only:
            continue
        name = key(voice, text)
        path = os.path.join(OUT, name + ".ogg")
        if " " not in text.strip():
            if force or not os.path.exists(path):
                words.append((voice, text, path))
        elif name not in done or not os.path.exists(path) or (redo and done[name] > 0.15):
            acted.append((voice, text, name, path))
    print("Näytellään %d lausetta, say-äänellä %d sanaa" % (len(acted), len(words)), flush=True)
    for voice, text, path in words:
        say(voice, text, path)
    engine = Engine() if acted else None
    for n, (voice, text, name, path) in enumerate(acted, 1):
        spoken = re.sub(r"[*♥]", "", text).replace("…", "...").strip()
        e, y = engine.best(style(voice, text), spoken, int(name[-6:], 16) % 100000 + (500 if redo else 0), reference(engine, voice))
        if not redo or name not in done or e < done[name]:
            write_ogg(y, engine.sr, path)
            done[name] = round(e, 3)
        with open(DONE, "w", encoding="utf-8") as f:
            json.dump(done, f, indent=0, sort_keys=True)
        print("%d/%d %s virhe %.2f: %s" % (n, len(acted), voice, e, text), flush=True)
    print("Valmis", flush=True)


if __name__ == "__main__":
    main()
