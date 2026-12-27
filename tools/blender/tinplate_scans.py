"""Tinplate Turbo's natural pieces, from CC0 scans (Poly Haven), the way lantern_garden.py makes them: miniature trees
(cards of the scan's own twigs over its own trunk), rocks, a real tyre and a real spanner, thinned for a game.
Run: blender -b --factory-startup -P tools/blender/tinplate_scans.py -- <out models dir> <Poly Haven downloads> [name ...]
Pictures of leaves go to <out>/../textures. Origins at the ground, game units.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lantern_garden as G
from lantern_garden import plant, small, K

JOBS = {
    "tree_broad": lambda: plant("island_tree_02", "tree_broad", 2.7, 0.42, 120, 900, seed=5),
    "tree_feather": lambda: plant("jacaranda_tree", "tree_feather", 3.1, 0.48, 120, 900, seed=3),
    "tree_fir": lambda: plant("fir_sapling_medium", "tree_fir", 3.3, 0.42, 130, 500, leaf_words=("twigs",), pick=[0], seed=4),
    "boulder_a": lambda: small("rock_09", None, "boulder_a", 1.5, 900, axis=0),
    "boulder_b": lambda: small("namaqualand_boulder_02", None, "boulder_b", 1.7, 900, axis=0),
    "tyre": lambda: small("old_tyre", None, "tyre", 0.72, 1200, axis=0),
}

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 3:]
    os.makedirs(G.TEX, exist_ok=True)
    K.OUT = G.OUT
    for k, fn in JOBS.items():
        if not want or k in want:
            K.reset()
            fn()
