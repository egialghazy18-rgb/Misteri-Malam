#!/usr/bin/env python3
"""Suara jumpscare lewat ElevenLabs Sound Effects. Key dari env ELEVEN_KEY."""
import json, os, sys, urllib.error, urllib.request

SFX = {
    "scream": ("Sudden terrifying female ghost shriek right in your ear, horror jumpscare, deep impact hit", 2.0),
}
key = os.environ.get("ELEVEN_KEY") or sys.exit("Isi dulu ELEVEN_KEY.")
os.makedirs("assets/sfx", exist_ok=True)
for name, (text, seconds) in SFX.items():
    req = urllib.request.Request("https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
        data=json.dumps({"text": text, "duration_seconds": seconds}).encode(),
        headers={"xi-api-key": key, "Content-Type": "application/json"})
    try:
        audio = urllib.request.urlopen(req, timeout=90).read()
    except urllib.error.HTTPError as e:
        sys.exit("ElevenLabs %s: %s" % (e.code, e.read().decode()[:300]))
    open("assets/sfx/%s.mp3" % name, "wb").write(audio)
    print("OK", name)
