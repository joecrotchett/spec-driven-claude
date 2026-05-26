#!/usr/bin/env python3
import json, sys, subprocess

data = json.load(sys.stdin)
msg = (data.get("message") or "").lower()

should_chime = ("permission" in msg) or ("waiting for your input" in msg)
if should_chime:
    # macOS
    try: subprocess.run(["afplay", "/System/Library/Sounds/Ping.aiff"], check=False)
    except FileNotFoundError: pass
    # Linux alternative:
    # subprocess.run(["paplay", "/usr/share/sounds/freedesktop/stereo/bell.oga"], check=False)
    # Windows alternative:
    # subprocess.run(["powershell", "-c", "(New-Object Media.SoundPlayer 'C:\\Windows\\Media\\chimes.wav').PlaySync()"], check=False)

sys.exit(0)
