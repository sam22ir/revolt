# Modern town farm: sources and licenses

The modern town has no farm sprite in the player's own AI-painted sheets, so the farm (`art/camp_modern/buildings/farm_1.webp`,
its scaffold and card) is our own Blender render: `tools/blender/modern_farm_town.py` -> `tools/town/farm_blender.png`, placed by
`tools/town/compose_town.py`. The barn, silos, crop rows, tractor, hay bales and fence are modelled procedurally in that script
(no outside assets). Four props are imported CC0 models from Poly Haven.

| Asset | Source | License |
| --- | --- | --- |
| `wooden_crate_01` | https://polyhaven.com/a/wooden_crate_01 | CC0 |
| `wooden_crate_02` | https://polyhaven.com/a/wooden_crate_02 | CC0 |
| `wooden_barrels_01` | https://polyhaven.com/a/wooden_barrels_01 | CC0 |
| `metal_jerrycan` | https://polyhaven.com/a/metal_jerrycan | CC0 |

License statement: https://polyhaven.com/license ("Our assets are all licensed as CC0"). CC0 needs no credit; it is recorded here anyway.

To rebuild (needs `pip install bpy`, plus numpy, pillow, scipy for the compose step; run from `apps/godot`):

    # download the 1k glTF of each asset above from https://api.polyhaven.com/files/<id> into <assets>/polyhaven/<id>/
    python3 tools/blender/modern_farm_town.py <assets> tools/town/farm_blender.png
    python3 tools/town/key_and_slice.py && python3 tools/town/compose_town.py

Not used: Quaternius "Farm Buildings Pack" (CC0, https://quaternius.com/packs/farmbuildings.html) and Kenney kits could not be downloaded
from the build container, so the barn and silos are our own models.
