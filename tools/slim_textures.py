#!/usr/bin/env python3
"""Sets the import options of a game's photographed textures so that its download stays small. Import afterwards.
Tiled scans stay compressed in video memory (each is read many times a pixel), roughness at half size; masks and
drawings, read once, are stored as WebP; so are the colours of scanned objects and animals (scan_<name>_col, pet_<name>_col, <name>_coat), whose other pictures go
to half size. Usage: tools/slim_textures.py godot/games/<id>/art/textures [keep-2048 ...] [-shrink-to-512 ...]"""
import glob, os, re, sys

folder, big = sys.argv[1], set(a for a in sys.argv[2:] if a[0] != "-")
small = set(a[1:] for a in sys.argv[2:] if a[0] == "-")
for p in glob.glob(folder + "/*.jpg.import") + glob.glob(folder + "/pet_*.png.import"):
    n = os.path.basename(p)[:-11]
    s = old = open(p).read()
    scan = n.endswith(("_col", "_nrm", "_rgh")) or n in ("detail", "paint_chip")
    if n.startswith(("scan_", "pet_")) and n.endswith("_col") or n.endswith("_coat"):
        scan = False
    half = n.endswith(("_rgh", "_arm")) or n.startswith("scan_") and n.endswith("_nrm")
    scan = scan or n.startswith("scan_") and n.endswith("_arm")
    limit = 0 if n in big else 512 if half or n in small else 1024
    for key, v in (("compress/mode", "2" if scan else "1"), ("compress/high_quality", "false"), ("compress/lossy_quality", "0.85"),
                   ("mipmaps/generate", "true"), ("process/size_limit", str(limit)), ("detect_3d/compress_to", "0")):
        s = re.sub(re.escape(key) + r"=.*", "%s=%s" % (key, v), s)
    if s != old:
        open(p, "w").write(s)
