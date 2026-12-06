# Opening movie plates

`night`, `fire`, `map`, `column`, `house`, `camp` (1296x2304 webp): the six shots of the opening movie (GDD §4.12). Rendered, not drawn. From `apps/godot` (the bpy venv is the one `camp_render.py` uses):

    /home/claude/scratch/bpyenv/bin/python tools/blender/bpy_run.py tools/blender/cine_shots.py final [names...]   # ~5 min for all six
    ... cine_shots.py draft [names...]                                                                              # small frames in /home/claude/shots

Never edit these by hand. `data/cinematic-art.json` (the plates' size and the pixel position of each light, chimney or sun) is written by the
same script; `CinematicModel` reads it. The camera moves, lines and effects of each shot live in `scripts/cinematic/cinematic_model.gd`.
`camp.webp` is also the launch screen's picture and the boot splash's source (`tools/title_splash.gd`).
