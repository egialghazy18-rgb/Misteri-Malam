#!/usr/bin/env python3
"""Buat suara dialog lewat ElevenLabs. Key dibaca dari env ELEVEN_KEY.
  python tools/make_voices.py --voices   daftar voice ID di akunmu
  python tools/make_voices.py --cek      daftar dialog dan jumlah karakter
  python tools/make_voices.py            buat mp3 yang belum ada"""
import ast, hashlib, json, os, re, sys, urllib.error, urllib.request

API = "https://api.elevenlabs.io/v1"
LINE = re.compile(r'\[\s*"([A-Z][A-Z .\']+)"\s*,\s*("(?:[^"\\]|\\.)*")\s*\]')

def lines():
    found = {}
    for path in ("scripts/story.gd", "scripts/game.gd"):
        for who, raw in LINE.findall(open(path, encoding="utf-8").read()):
            found[ast.literal_eval(raw)] = who
    return found

def call(url, body=None):
    key = os.environ.get("ELEVEN_KEY") or sys.exit("Isi dulu ELEVEN_KEY.")
    req = urllib.request.Request(API + url, data=json.dumps(body).encode() if body else None,
                                 headers={"xi-api-key": key, "Content-Type": "application/json"})
    try:
        return urllib.request.urlopen(req, timeout=90).read()
    except urllib.error.HTTPError as e:
        sys.exit("ElevenLabs %s: %s" % (e.code, e.read().decode()[:300]))

if "--voices" in sys.argv:
    for v in json.loads(call("/voices"))["voices"]:
        print(v["voice_id"], v["name"])
    sys.exit()

todo = lines()
if "--cek" in sys.argv:
    for text, who in todo.items():
        print("%s: %s" % (who, text))
    print(len(todo), "dialog,", sum(map(len, todo)), "karakter, tokoh:", sorted(set(todo.values())))
    sys.exit()

voices = json.load(open("tools/voices.json"))
os.makedirs("assets/voice", exist_ok=True)
for text, who in todo.items():
    out = "assets/voice/%s.mp3" % hashlib.md5(text.encode()).hexdigest()
    if os.path.exists(out):
        continue
    audio = call("/text-to-speech/%s?output_format=mp3_44100_128" % voices.get(who, voices["default"]),
                 {"text": text, "model_id": "eleven_multilingual_v2"})
    open(out, "wb").write(audio)
    print("OK", who, text[:40])
