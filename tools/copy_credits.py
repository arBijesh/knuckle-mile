"""Copies the licence tables to assets/credits as .txt, which Godot packs unchanged."""
import pathlib

out = pathlib.Path("assets/credits")
out.mkdir(parents=True, exist_ok=True)
for f in sorted(pathlib.Path("licenses").glob("*.csv")):
    (out / (f.stem + ".txt")).write_bytes(f.read_bytes())
    print("credits:", f.stem)
