"""Offline asset/integration validation of the public sounds; does NOT replace a Godot runtime check or listening."""
from pathlib import Path
import array, re, subprocess, wave
ROOT = Path(__file__).resolve().parents[1]
manager = (ROOT/"scripts/audio/game_audio.gd").read_text(encoding="utf-8")
table = manager.split("const STREAMS := {", 1)[1].split("\n}", 1)[0]
events = set(re.findall(r'^\t"(\w+)": \[\[', table, re.M))
paths = re.findall(r'"res://(assets/audio/sfx/[^"]+\.wav)", (-?[\d.]+)\]', table)
files = [p for p, _ in paths]
assert len(files) == len(set(files)) and set(files) == {str(p.relative_to(ROOT)).replace("\\", "/") for p in (ROOT/"assets/audio/sfx").glob("*.wav")}, "table and folder agree"
for rel, db in paths:
    with wave.open(str(ROOT/rel)) as f:
        assert f.getsampwidth() == 2 and f.getframerate() == 48000 and f.getnchannels() in (1, 2), rel
        n, ch = f.getnframes(), f.getnchannels()
        data = array.array("h", f.readframes(n))
    assert 0 < n/48000 < 5.0, rel
    assert 1000 < max(abs(v) for v in data) < 32000, rel
    assert max(abs(v) for v in data[-ch:]) < 300, rel          # no click at the end
    assert -24.0 <= float(db) <= 6.0, (rel, db)
same = dict(re.findall(r'"(\w+)": "(\w+)"', manager.split("const SAME_AS := {", 1)[1].split("}", 1)[0]))
assert set(same.values()) <= events and not set(same) & events
only = set(re.findall(r'"(\w+)"', re.search(r"const PACK_ONLY := (\[.*?\])", manager)[1]))
assert not only & (events | set(same))
known = events | set(same) | only
for p in (ROOT/"scripts").rglob("*.gd"):
    text = p.read_text(encoding="utf-8")
    for event in re.findall(r'(?:play_sfx|_play_worldmap_sfx)\("([a-z_]+)"', text) + (re.findall(r'\t_sound\("([a-z_]+)"', text) if p.name == "battle3d_engine_play.gd" else []) + re.findall(r'"sfx_id", ?"([a-z_]+)"', text):
        assert event in known, (p, event)
assert 'GameAudio="*res://scripts/audio/game_audio.gd"' in (ROOT/"project.godot").read_text(encoding="utf-8")
assert 'node.bus = VIDEO_BUS' in manager
assert 'set_bus_mute(video_index, not _video_enabled or _video_volume <= 0.0)' in manager
assert 'RandomNumberGenerator.new()' in manager
# The chosen sounds are not public: nothing of the private folder but its note may be tracked.
tracked = subprocess.run(["git", "ls-files", "sound_pack"], cwd=ROOT, capture_output=True, text=True).stdout.split()
assert set(tracked) <= {"sound_pack/.gdignore", "sound_pack/README.txt"}, tracked
assert "/sound_pack/*" in (ROOT/".gitignore").read_text(encoding="utf-8")
print("PASS: %d sounds for %d events, %d shared events; call IDs known; private folder not tracked" % (len(files), len(events), len(same)))
print("NOT RUN: Godot parser, import, scene execution and listening QA")
