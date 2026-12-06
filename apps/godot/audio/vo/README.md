# Opening movie narration

One clip per shot and language: `en/<shot id>.ogg` and `ar/<shot id>.ogg` (night, fire, map, column, house, camp). French has subtitles only.
`CinematicModel.voice_path` finds them; `CinematicScene` plays each one when its line comes in. A GUT test checks that every clip exists and ends
before its subtitle fades out (shot length - 0.6 s delay - 0.6 s fade), so a longer take means a longer shot in `CinematicModel.SHOTS`.

## How they were made (6 Dec 2026)

ElevenLabs text to speech, model `eleven_v4` (audio tags), one take per line, in the workspace flow
https://elevenlabs.io/app/flows/n1sENxfDoNu9jUn7ZYaj (the first voices, Michael and Sami, are still there as earlier takes).

- English voice: Bill Adams, an old, deep, gritty storyteller (`V2bPluzT7MuirpucVAKH`).
- Arabic voice: Suhail Jouaneh, deep mature Fusha (`vRVc2UEclSTO2Z2n6vY5`). The Arabic is fully vowelled so the reading is fixed.
- Each prompt is the subtitle (the `cinematic.line.*` locale key) with a delivery tag in front, such as `[softly] [slowly]` or `[slowly] [warmly]`, `…` for a held beat and `[short pause]` between the three short phrases of the house shot.
- `tools/voiceover_process.py` trims, levels (speech at -20 dB RMS), limits and encodes the downloaded mp3s into these ogg files.

## Before release

- Both voices are ElevenLabs library voices: check the plan's commercial licence covers a shipped game, and that the store listing's AI-content disclosure (Google Play) mentions synthetic voice.
- The lines want a native read (ar, fr) and the historian gate (GDD section 6). If a line changes, regenerate its clip in both languages.
