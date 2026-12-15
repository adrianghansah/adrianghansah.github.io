#!/usr/bin/env bash
# Re-encodes raw H-RO-MPC media into web-sized assets under static/.
# Usage: tools/build_media.sh path/to/H-RO-MPC/static
set -euo pipefail

SRC="${1:?usage: tools/build_media.sh path/to/H-RO-MPC/static}"
OUT="$(dirname "$0")/../static"
VID="$OUT/videos"
IMG="$OUT/images"
mkdir -p "$VID" "$IMG" "$OUT/pdfs" "$OUT/css" "$OUT/js"

X264=(-c:v libx264 -preset slow -pix_fmt yuv420p -movflags +faststart)

clip() {
  local ss="$1" t="$2" src="$3" name="$4" poster="$5"
  ffmpeg -v error -y -ss "$ss" -t "$t" -i "$SRC/$src" \
    -vf "scale=1280:-2,fps=30" "${X264[@]}" -crf 26 -an "$VID/$name.mp4"
  ffmpeg -v error -y -ss "$poster" -i "$VID/$name.mp4" -vframes 1 -q:v 4 "$VID/$name.jpg"
}

img() {
  ffmpeg -v error -y -i "$SRC/$1" -vf "scale=${3:--1}:-2,format=yuvj420p" -q:v 3 "$IMG/$2"
}

img images/control_architecture.png architecture.jpg 1400
img images/dsrb_model.png           dsrb.jpg          900
img images/gait_tiles.png           gait_tiles.jpg    1400
img images/yaw.png                  yaw.jpg           900
img images/robustness.png           robustness.jpg    900
ffmpeg -v error -y -i "$SRC/images/hero.png" \
  -vf "scale=1200:630:force_original_aspect_ratio=decrease,pad=1200:630:(ow-iw)/2:(oh-ih)/2:white" \
  -q:v 3 "$IMG/social.jpg"
cp "$SRC/pdfs/ROM_CIMPC_Poster.pdf" "$OUT/pdfs/poster.pdf"

clip 0 8 videos/dsrb_arms.mp4    dsrb_arms    2
clip 2 8 videos/sagittal.mp4     sagittal     2
clip 2 8 videos/frontal.mp4      frontal      2
clip 2 6 videos/grass.mp4        grass        2
clip 2 6 videos/pavement.mp4     pavement     2
clip 2 6 videos/indoor_grass.mp4 indoor_grass 2
clip 2 6 videos/step_down.mp4    gym_mats     2

# Push windows: strike ~1 s into each 4 s clip so the contact and recovery are visible
# (previous -ss 3 cut off just as / before the pole hit).
# Pre-cut each segment so seeks are accurate before xfade (multi -ss/-i is unreliable).
TEASER_TMP="$(mktemp -d)"
cleanup_teaser() { rm -rf "$TEASER_TMP"; }
trap cleanup_teaser EXIT
ffmpeg -v error -y -i "$SRC/videos/sagittal.mp4" -ss 6.0 -t 4 \
  -vf "scale=1280:720,fps=30,setsar=1" "${X264[@]}" -an "$TEASER_TMP/a.mp4"
ffmpeg -v error -y -i "$SRC/videos/frontal.mp4" -ss 5.5 -t 4 \
  -vf "scale=1280:720,fps=30,setsar=1" "${X264[@]}" -an "$TEASER_TMP/b.mp4"
ffmpeg -v error -y -i "$SRC/videos/grass.mp4" -ss 4 -t 4 \
  -vf "scale=1280:720,fps=30,setsar=1" "${X264[@]}" -an "$TEASER_TMP/c.mp4"
ffmpeg -v error -y -i "$SRC/videos/pavement.mp4" -ss 4 -t 4 \
  -vf "scale=1280:720,fps=30,setsar=1" "${X264[@]}" -an "$TEASER_TMP/d.mp4"
ffmpeg -v error -y -i "$SRC/videos/step_down.mp4" -ss 4 -t 4 \
  -vf "scale=1280:720,fps=30,setsar=1" "${X264[@]}" -an "$TEASER_TMP/e.mp4"
ffmpeg -v error -y \
  -i "$TEASER_TMP/a.mp4" -i "$TEASER_TMP/b.mp4" -i "$TEASER_TMP/c.mp4" \
  -i "$TEASER_TMP/d.mp4" -i "$TEASER_TMP/e.mp4" \
  -filter_complex "\
[0:v][1:v]xfade=transition=fade:duration=0.4:offset=3.6[ab];\
[ab][2:v]xfade=transition=fade:duration=0.4:offset=7.2[abc];\
[abc][3:v]xfade=transition=fade:duration=0.4:offset=10.8[abcd];\
[abcd][4:v]xfade=transition=fade:duration=0.4:offset=14.4[v]" \
  -map "[v]" "${X264[@]}" -crf 25 -an "$VID/teaser.mp4"
ffmpeg -v error -y -ss 1.0 -i "$VID/teaser.mp4" -vframes 1 -q:v 3 "$VID/teaser.jpg"
cleanup_teaser
trap - EXIT

ffmpeg -v error -y -i "$SRC/videos/overview.mp4" \
  -vf "scale=1280:-2" "${X264[@]}" -crf 25 -c:a aac -b:a 96k "$VID/experiments.mp4"
ffmpeg -v error -y -ss 8 -i "$VID/experiments.mp4" -vframes 1 -q:v 3 "$VID/experiments.jpg"

du -sh "$OUT" "$VID"/*.mp4
