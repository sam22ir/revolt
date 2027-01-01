#!/bin/bash
# Makes the studio's opening film for the game from the studio's own video (1080x1920, 15 s): the whole of it, for a phone's first start, and
# its last seconds, for every other. Theora is read with the old BT.601 colours, so they are turned to those here. The sound is kept apart, so it plays on when a frame is late.
#   tools/studio_film.sh <video.mp4>      (from apps/godot; needs ffmpeg with libtheora and libvorbis)
set -e
FROM=9.85 TO=13.95
cut() { # name, seconds from, seconds long, where the sound fades out
  ffmpeg -v error -y -ss "$2" -i "$SRC" -t "$3" -an -vf "scale=720:1280:flags=lanczos:in_color_matrix=bt709:out_color_matrix=bt601,format=yuv420p" -c:v libtheora -q:v 9 -g 30 "video/$1.ogv"
  ffmpeg -v error -y -ss "$2" -i "$SRC" -t "$3" -vn -af "afade=t=in:d=0.05,afade=t=out:st=$4:d=0.5" -c:a libvorbis -q:a 5 "video/$1.ogg"
}
SRC="$1"
cut studio 0 15 14.5
cut studio_short $FROM "$(echo "$TO - $FROM" | bc)" "$(echo "$TO - $FROM - 0.5" | bc)"
