"""Sings the first line of public-domain songs with an open voice and turns it round.
Voice: Piper "thorsten high" (CC0 recordings), one syllable at a time; WORLD puts each on its note.
usage: python sing.py <voice.onnx> <out dir> [ids...]   (piper-tts, pyworld, soundfile, scipy)
Writes <id>.wav (forwards), <id>_r.wav (backwards) and songs.json for the game."""
import json, sys, wave, os
import numpy as np, pyworld as pw, soundfile as sf
from piper import PiperVoice, SynthesisConfig
V, OUT, ONLY = sys.argv[1], sys.argv[2], sys.argv[3:]
# syllables as sounds | semitones above the root | beats ("a+b": several notes on one syllable)
SONGS = {
 "stille_nacht": ("Stille Nacht", "ʃtˈɪ lə nˈaxt hˈaɪ lɪ ɡə nˈaxt", "7+9 7 4 7 9 7 4", "1+.5 .6 1.6 1 .5 .6 1.8", .50),
 "tannenbaum": ("O Tannenbaum", "ˈoː tˈa nən bˈaʊm ˈoː tˈa nən bˈaʊm", "-5 0 0 0 2 4 4 4", ".6 .8 .5 1.4 .6 .8 .5 1.6", .44),
 "kinderlein": ("Ihr Kinderlein, kommet", "ˈiːɾ kˈɪn dɜ lˈaɪn kˈɔ mət ˈoː kˈɔ mət", "7 7 4 7 7 4 7 5 2", ".6 1 .6 .6 1 .6 .6 1 1.4", .44),
 "froehliche": ("O du fröhliche", "ˈoː dˈuː fɾˈøː lɪ çə ˈoː dˈuː zˈeː lɪ ɡə", "7 9 7+5 4 5 7 9 7+5 4 5", "1 1 1+.4 .7 1 1 1 1+.4 .7 1.4", .42),
 "alle_jahre": ("Alle Jahre wieder", "ˈa lə jˈɑː ɾə vˈiː dɜ", "7 9 7 5 4 2", "1.4 .6 1 1 1.6 1.8", .42),
 "jingle_bells": ("Jingle Bells", "dʒˈɪŋ ɡəl bˈɛls dʒˈɪŋ ɡəl bˈɛls", "4 4 4 4 4 4", "1 1 1.8 1 1 2", .36),
 "entchen": ("Alle meine Entchen", "ˈa lə mˈaɪ nə ˈɛnt çən", "0 2 4 5 7 7", "1 1 1 1 1.8 2", .40),
 "haenschen": ("Hänschen klein", "hˈɛns çən klˈaɪn ɡˈɪŋ ˈa lˈaɪn", "7 4 4 5 2 2", "1 1 1.8 1 1 2", .42),
 "bruder_jakob": ("Bruder Jakob", "bɾˈuː dɜ jˈɑː kɔp bɾˈuː dɜ jˈɑː kɔp", "0 2 4 0 0 2 4 0", "1 1 1 1 1 1 1 1.4", .44),
 "fuchs": ("Fuchs, du hast die Gans gestohlen", "fˈʊks dˈuː hˈast dˈiː ɡˈans ɡə ʃtˈoː lən", "0 2 4 5 7 7 7 7", "1 1 1 1 1 1 1.2 1.4", .42),
 "mond": ("Der Mond ist aufgegangen", "dˈeːɾ mˈoːnt ˈɪst ˈaʊf ɡə ɡˈa ŋən", "0 2 0 5 4 2 0", "1 1 1 1 1 1.4 1.6", .44),
 "geburtstag": ("Zum Geburtstag viel Glück", "tsˈʊm ɡə bˈuːɾts tˈɑːk fˈiːl ɡlˈʏk", "-5 -5 -3 -5 0 -1", ".7 .5 1 1 1.1 1.8", .50),
 "backe_kuchen": ("Backe, backe Kuchen", "bˈa kə bˈa kə kˈuː xən", "7 7 9 9 7 4", "1 1 1 1 1.6 1.8", .38),
 "kuckuck": ("Kuckuck, Kuckuck, ruft’s aus dem Wald", "kˈʊ kˈʊk kˈʊ kˈʊk ɾˈuːfts ˈaʊs dˈeːm vˈalt", "7 4 7 4 2 0 2 0", ".8 1.4 .8 1.4 1 .8 .8 1.8", .42),
 "weihnachtsmann": ("Morgen kommt der Weihnachtsmann", "mˈɔɾ ɡən kˈɔmt dˈeːɾ vˈaɪ naxts mˈan", "0 0 7 7 9 9 7", "1 1 1 1 1 1 2", .44),
 "summ": ("Summ, summ, summ", "zˈʊm zˈʊm zˈʊm bˈiːn çən zˈʊm hɛ ɾˈʊm", "7 5 4 2 4 5 2 0", "1 1 1.6 .8 .8 .8 .8 1.8", .42),
 "guten_abend": ("Guten Abend, gut Nacht", "ɡˈuː tən ˈɑː bənt ɡˈuːt nˈaxt", "4 4 7 4 4 7", ".7 .7 1.6 .7 1 2", .48),
 "freude": ("Freude, schöner Götterfunken", "fɾˈɔø də ʃˈøː nɜ ɡˈœ tɜ fˈʊŋ kən", "4 4 5 7 7 5 4 2", "1 1 1 1 1 1 1 1.4", .42),
 "himmel_hoch": ("Vom Himmel hoch, da komm ich her", "fˈɔm hˈɪ məl hˈoːx dˈɑː kˈɔm ˈɪç hˈeːɾ", "0 -1 -3 -1 -5 -3 -1 0", "1 1 1 1.2 1 1 1 1.6", .42),
 "ros": ("Es ist ein Ros entsprungen", "ˈɛs ˈɪst ˈaɪn ɾˈoːs ɛnt ʃpɾˈʊ ŋən", "7 7 7 9 7 7 4", "1 1 1 1.2 1 1.2 1.6", .44),
 "macdonald": ("Old MacDonald Had a Farm", "ˈoːlt mək dˈɔ nəlt hˈɛt ˈə fˈɑːm", "0 0 0 -5 -3 -3 -5", "1 1 1 1 1 1 2", .38),
}
SPELL = [("aɪ", "ia"), ("aʊ", "ua"), ("ɔø", "io"), ("ts", "st"), ("ks", "sk"), ("dʒ", "schd"), ("øː", "öö"), ("ɑː", "aa"), ("oː", "oo"), ("uː", "uu"), ("iː", "ii"), ("eː", "ee"),
 ("ʃ", "sch"), ("ç", "ch"), ("x", "ch"), ("ŋ", "ng"), ("ə", "e"), ("ɜ", "a"), ("ɾ", "r"), ("ɡ", "g"), ("ɪ", "i"), ("ʊ", "u"), ("ɛ", "ä"), ("ɔ", "o"), ("ʏ", "ü"), ("œ", "ö"), ("v", "w"), ("z", "s")]
def back(syl):
    """How the syllable reads backwards, in letters a German reader says right."""
    s, out = syl.replace("ˈ", ""), []
    while s:
        for a, b in SPELL:
            if s.startswith(a): out.append(b); s = s[len(a):]; break
        else: out.append(s[0]); s = s[1:]
    w = "".join(reversed(out)); return w.replace("chsch", "ch-sch")
voice = PiperVoice.load(V); SR = voice.config.sample_rate; HOP = 5.0
def syllable(ph):
    a = voice.phoneme_ids_to_audio(voice.phonemes_to_ids(list(ph) + ["."]), SynthesisConfig(length_scale=1.35, noise_scale=.35, noise_w_scale=.3))
    a = np.asarray(a[0] if isinstance(a, tuple) else a, dtype=np.float64).ravel(); a /= max(1e-6, np.abs(a).max())
    e = np.sqrt(np.convolve(a * a, np.ones(220) / 220, "same")); on = np.where(e > .035)[0]
    a = a[max(0, on[0] - 200):on[-1] + 400]; return a / np.sqrt((a * a).mean()) * .12
def sing(a, notes, secs):
    f0, t = pw.harvest(a, SR, f0_floor=60, f0_ceil=400, frame_period=HOP); sp = pw.cheaptrick(a, f0, t, SR); ap = pw.d4c(a, f0, t, SR)
    n, want = len(f0), int(sum(secs) * 1000 / HOP); v = np.where(f0 > 0)[0]
    # consonants keep their length, the middle of the vowel is held
    A, B = (v[0] + min(8, len(v) // 3), v[-1] - min(8, len(v) // 3)) if len(v) > 6 else (n // 3, 2 * n // 3)
    head, tail = A, n - B
    if head + tail > want * .8: k = want * .8 / (head + tail); head, tail = int(head * k), int(tail * k)
    pos = np.concatenate([np.linspace(0, A, head, False), np.linspace(A, B, want - head - tail, False), np.linspace(B, n - 1, tail)])
    i = np.clip(np.round(pos).astype(int), 0, n - 1); voiced = f0[i] > 0
    voiced[head:want - tail] = True
    cut = np.cumsum([0] + list(secs)); T = np.arange(want) * HOP / 1000; m = np.zeros(want)
    for k, x in enumerate(notes): m[(T >= cut[k]) & (T < cut[k + 1] + 1)] = x
    m = np.convolve(np.pad(m, 6, "edge"), np.ones(13) / 13, "valid")
    m += .32 * np.sin(2 * np.pi * 5.4 * T) * np.clip((T - .22) / .3, 0, 1)
    f = np.where(voiced, 440 * 2 ** ((m - 69) / 12), 0.)
    s2 = sp[i]; a2 = ap[i].copy(); a2[head:want - tail] = np.minimum(a2[head:want - tail], np.median(a2[head:want - tail], 0))
    y = pw.synthesize(f, s2.copy(order="C"), a2.copy(order="C"), SR, HOP); r = int(.012 * SR); y[:r] *= np.linspace(0, 1, r); y[-r:] *= np.linspace(1, 0, r); return y
def room(y):
    """A small bright room, the same forwards and backwards."""
    out = np.concatenate([y, np.zeros(int(.25 * SR))]); rng = np.random.default_rng(3)
    k = rng.normal(size=int(.25 * SR)) * np.exp(-np.arange(int(.25 * SR)) / (.055 * SR)); k /= np.sqrt((k * k).sum())
    w = np.convolve(y, k)[:len(out)]; out[:len(w)] += .16 * w; return out
table = []
for id_, (title, syl, notes, beats, beat) in SONGS.items():
    syl, notes, beats = syl.split(), notes.split(), beats.split(); assert len(syl) == len(notes) == len(beats), id_
    N = [[float(q) for q in x.split("+")] for x in notes]; flat = sorted(q for x in N for q in x); root = 54 - round((flat[0] + flat[-1]) / 2)
    table.append({"q": id_, "title": title, "say": [back(s) for s in reversed(syl)]})
    if ONLY and id_ not in ONLY: continue
    y = room(np.concatenate([sing(syllable(s), [root + q for q in n], [float(q) * beat for q in b.split("+")]) for s, n, b in zip(syl, N, beats)]))
    y = np.tanh(y / np.abs(y).max() * 1.5) * .8; table[-1]["sec"] = round(len(y) / SR, 2)
    table[-1]["len"] = [round(sum(float(q) for q in b.split("+")) * beat, 2) for b in reversed(beats)]
    table[-1]["env"] = [round(float(v), 2) for v in (lambda e: e / e.max())(np.array([np.sqrt((q * q).mean()) for q in np.array_split(y[::-1], 80)]))]
    sf.write(f"{OUT}/{id_}.wav", y, SR); sf.write(f"{OUT}/{id_}_r.wav", y[::-1], SR); print(id_, table[-1]["sec"], table[-1]["say"], flush=True)
if not ONLY: json.dump(table, open(f"{OUT}/songs.json", "w"), ensure_ascii=False, indent=None, separators=(",", ":"))
