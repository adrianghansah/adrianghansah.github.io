#!/usr/bin/env bash
# Re-encodes raw paper media into web-sized assets under static/.
# Usage: tools/build_media.sh path/to/raw/media
set -euo pipefail

SRC="${1:?usage: tools/build_media.sh path/to/raw/media}"
OUT="$(dirname "$0")/../static"
VID="$OUT/videos"
IMG="$OUT/images"
mkdir -p "$VID" "$IMG"

X264=(-c:v libx264 -preset slow -pix_fmt yuv420p -movflags +faststart)

# clip <src> <start> <duration> <name> <poster time within clip> [crop filter]
clip() {
  local src="$1" ss="$2" t="$3" name="$4" poster="$5" crop="${6:+$6,}"
  ffmpeg -v error -y -ss "$ss" -t "$t" -i "$SRC/$src" \
    -vf "${crop}scale=1280:-2,fps=30" "${X264[@]}" -crf 26 -an "$VID/$name.mp4"
  ffmpeg -v error -y -ss "$poster" -i "$VID/$name.mp4" -vframes 1 -q:v 4 "$VID/$name.jpg"
}

# Gallery clips
clip IMG_0970.MOV   7   9   running_outdoor  4.5
clip IMG_0923.mov   4.75 2.15 grass          1.0  crop=1010:568:670:242
clip IMG_0920.MOV   7   11  hop_sand         4.5
clip IMG_0966.MOV   14  16  hop_turn         8
clip IMG_9808.MOV   0   16  turn_lateral     8
clip IMG_0917.MOV   0   12  walking          6

# Night sprint (separate ROM/FOM pair), kept with sound
ffmpeg -v error -y -ss 8.5 -t 17 -i "$SRC/running.mp4" \
  -vf "scale=1280:-2,fps=30" "${X264[@]}" -crf 26 -c:a aac -b:a 96k "$VID/running_night.mp4"
ffmpeg -v error -y -ss 1.5 -i "$VID/running_night.mp4" -vframes 1 -q:v 4 "$VID/running_night.jpg"

# Simulation: ROM rollout -> whole-body reference -> full-order tracking
ffmpeg -v error -y -i "$SRC/Screencast from 12-08-2026 12_47_09 AM (online-video-cutter.com).mp4" \
  -vf "crop=2432:1368:64:60,scale=1280:-2,fps=30" "${X264[@]}" -crf 24 -an "$VID/sim_rom_fom.mp4"
ffmpeg -v error -y -ss 3 -i "$VID/sim_rom_fom.mp4" -vframes 1 -q:v 4 "$VID/sim_rom_fom.jpg"

# Teaser montage
ffmpeg -v error -y \
  -ss 13   -t 4.5 -i "$SRC/IMG_0970.MOV" \
  -ss 9    -t 7   -i "$SRC/IMG_0920.MOV" \
  -ss 19.5 -t 7   -i "$SRC/IMG_0966.MOV" \
  -ss 2.5  -t 7   -i "$SRC/IMG_9808.MOV" \
  -filter_complex "\
[0:v]scale=1280:720,fps=30,setsar=1[a];\
[1:v]scale=1280:720,fps=30,setsar=1[b];\
[2:v]scale=1280:720,fps=30,setsar=1[c];\
[3:v]scale=1280:720,fps=30,setsar=1[d];\
[a][b]xfade=transition=fade:duration=0.4:offset=4.1[ab];\
[ab][c]xfade=transition=fade:duration=0.4:offset=10.7[abc];\
[abc][d]xfade=transition=fade:duration=0.4:offset=17.3[v]" \
  -map "[v]" "${X264[@]}" -crf 25 -an "$VID/teaser.mp4"
ffmpeg -v error -y -i "$VID/teaser.mp4" -vframes 1 -q:v 3 "$VID/teaser.jpg"

# Full experiments video (with audio)
ffmpeg -v error -y -ss 10 -i "$SRC/humanoids_2026_experiments.mp4" \
  -vf "scale=1280:-2" "${X264[@]}" -crf 25 -c:a aac -b:a 96k "$VID/experiments.mp4"
ffmpeg -v error -y -ss 14 -i "$VID/experiments.mp4" -vframes 1 -q:v 3 "$VID/experiments.jpg"

# Figures
# Transparent PNGs are flattened onto white before JPEG encoding.
img() {
  ffmpeg -v error -y -i "$SRC/$1" -filter_complex \
    "[0]format=rgba,split[a][b];[a]drawbox=c=white:t=fill[bg];[bg][b]overlay,scale='min($3,iw)':-2" \
    -q:v 3 "$IMG/$2"
}
img hero.jpg                     overview.jpg        2000
img architecture_final.jpg       two_stage.jpg       2400
img velocity_tracking.png        sim_tracking.jpg    2000
img twist_tracking_hardware.png  hw_tracking.jpg     1351

# Social preview (1200x630)
ffmpeg -v error -y -i "$SRC/hero.jpg" \
  -vf "scale=1200:-2,pad=1200:630:(ow-iw)/2:(oh-ih)/2:white" -q:v 3 "$IMG/social.jpg"

du -sh "$OUT"/* "$VID"/*.mp4
