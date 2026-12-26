#!/usr/bin/env python3
"""Writes the Godot import settings of the sheets: compressed for the graphics chip, with smaller sizes for the distance."""
import glob, os
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "signs")
for f in glob.glob(T + "/signs_*.webp") + glob.glob(T + "/signs_*.png"):
    b = os.path.basename(f); cut = b.startswith(("signs_road_c", "signs_walls_c"))
    open(f + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/textures/signs/{b}"

[params]

compress/mode=2
compress/high_quality=true
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
mipmaps/preserve_alpha_test_coverage={"true" if cut else "false"}
mipmaps/alpha_test_threshold=0.5
roughness/mode=1
process/fix_alpha_border=false
process/premult_alpha=false
process/normal_map_invert_y=false
process/size_limit=0
detect_3d/compress_to=0
''')
