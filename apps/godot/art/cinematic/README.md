# Opening movie plates

`night`, `fire`, `map`, `column`, `house`, `camp` (1536x2304 webp): the six shots of the opening movie (GDD §4.12). Made with Lamsa Studio on
29 December 2026 in the style of `art/story/` (see `art/CREDITS-pictures.md`), 1024x1536, enlarged and lightly sharpened. Nameless people, no faces.

To replace one: a tall picture (2:3), the subject in the middle 45% of the width (the narrowest phone shows no more), the lower quarter dark for
the subtitle. Then set the pixel position of its fire, lamp, sun or chimney in `data/cinematic-art.json`; `CinematicModel` reads it. The camera
moves, lines and effects of each shot live in `scripts/cinematic/cinematic_model.gd`.
`camp.webp` is also the launch screen's picture and the boot splash's source: run `tools/title_splash.gd` after changing it.
