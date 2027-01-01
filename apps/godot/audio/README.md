# Sound

`GameSound` (`scripts/sound/game_sound.gd`) plays everything: `GameSound.play("tap")` from anywhere. How loud each of the camp's beds is
follows where the player looks (`sound_model.gd`). To change a sound, replace its file; to add one, drop an `.ogg` in `ui/` or `camp/` and play it by
its name.

- `music/` and `ui/`: composed in code by `tools/sound/make_music.py` (a gasba-like flute, a bendir, a plucked string). Nothing sampled, nothing to license.
  `ui/blast.ogg` (a gate giving way) is made the same way by `tools/sound/make_blast.py`.
  The fight's own (`rifle1` to `3`, `far1`, `far2`, `ricochet`, `thud`, `blow`, `whoosh`) by `tools/sound/make_fight.py`.
- `camp/`: ElevenLabs sound effects (`eleven_text_to_sound_v3`), levelled and made to loop by `tools/sound/build_sounds.py`.
  `camp/rain.ogg` is made in code (`tools/sound/make_rain.py`).
- `people/`: the five people's lines in Darija (`<who>_<line>.ogg`, the keys `people.<who>.say.*`), ElevenLabs speech (`eleven_v4`), all in the workspace flow
  https://elevenlabs.io/app/flows/FwFgTcFeVSwVWi3JcfMM . One take per person holds all their lines, `[long pause]` between them; `build_sounds.py` cuts it by the
  word times that come with it. Voices: Salah `wZ6E1XvJnMjmRvpvp2vY` (Amin), Rabah `dbXZnF5pfQqN00XGwlRF` (Ben Chamsou) and Kaddour `tBRg3CVXzLEo4QScAJVD` (Ilyas osm)
  are Algerian. No Algerian woman's voice was to be found: Yamina `0EwfrIGiO9mBMBnXdV23` (Amany, Egyptian) and Zohra `dmb2jqzuX7Ncu83SYakP` (Kuwther, Saudi) are
  asked for an Algerian accent. **Wanted: real Algerian women's voices.**
- `vo/`, `cinematic_bed.ogg`: the opening movie (`vo/README.md`).

## Before release

The Darija lines want a native ear. Check the ElevenLabs plan's commercial licence, and mention synthetic voices in Google Play's AI disclosure.
