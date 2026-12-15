#!/usr/bin/env bash
# Re-encodes raw IROS 2024 media into web-sized assets under static/.
# Usage: tools/build_media.sh path/to/iros_2024
set -euo pipefail

SRC="${1:?usage: tools/build_media.sh path/to/iros_2024}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/static"
VID="$OUT/videos"
IMG="$OUT/images"
mkdir -p "$VID" "$IMG"

X264=(-c:v libx264 -preset slow -pix_fmt yuv420p -movflags +faststart)

clip() {
  local src="$1" ss="$2" t="$3" name="$4" poster="$5"
  ffmpeg -v error -y -ss "$ss" -t "$t" -i "$SRC/$src" \
    -vf "scale=1280:-2,fps=30" "${X264[@]}" -crf 26 -an "$VID/$name.mp4"
  ffmpeg -v error -y -ss "$poster" -i "$VID/$name.mp4" -vframes 1 -q:v 4 "$VID/$name.jpg"
}

pdf_img() {
  local pdf="$1" name="$2" width="${3:-1400}"
  local tmp
  tmp="$(mktemp -d)"
  pdftoppm -png -r 200 -f 1 -l 1 "$SRC/$pdf" "$tmp/page"
  ffmpeg -v error -y -i "$tmp/page-1.png" \
    -vf "scale='min($width,iw)':-2,format=yuvj420p" -q:v 3 "$IMG/$name.jpg"
  rm -rf "$tmp"
}

img() {
  ffmpeg -v error -y -i "$SRC/$1" \
    -filter_complex "[0]format=rgba,split[a][b];[a]drawbox=c=white:t=fill[bg];[bg][b]overlay,scale='min($3,iw)':-2" \
    -q:v 3 "$IMG/$2.jpg"
}

# Figures
pdf_img control_architecture.pdf architecture 1600
pdf_img blending_updated.pdf      blending     1400
pdf_img gait_tiles.pdf            gait_tiles   1600
pdf_img phase_portrait_sim.pdf    phase        1100
pdf_img hardware_velocity.pdf     hw_velocity  1400
pdf_img push_updated.pdf          push         1600
pdf_img terrain.pdf               terrain      1400
img hlip_nominal.jpg              hlip_nominal 900
img hlip_model_impact.jpg         hlip_impact  900
img adam_hero_walk.png            hero         1400
# Compact HLIP for side-by-side layout with blending
ffmpeg -v error -y -i "$IMG/hlip_nominal.jpg" -vf "scale=700:-2" -q:v 3 "$IMG/hlip.jpg"

# Social preview (1200x630)
ffmpeg -v error -y -i "$IMG/hero.jpg" \
  -vf "scale=1200:630:force_original_aspect_ratio=decrease,pad=1200:630:(ow-iw)/2:(oh-ih)/2:white" \
  -q:v 3 "$IMG/social.jpg"

# Gallery / results clips
clip walking.mp4                 2  12  walking       4
clip walking_push_recovery.mp4   2  14  push_recovery 5
clip walking_rough_terrain.mp4   8  14  rough_terrain 5
clip walking_first_success.mp4   4  10  first_walk    3

# Teaser montage: walking + push + terrain
ffmpeg -v error -y \
  -ss 4  -t 5 -i "$SRC/walking.mp4" \
  -ss 8  -t 5 -i "$SRC/walking_push_recovery.mp4" \
  -ss 20 -t 5 -i "$SRC/walking_rough_terrain.mp4" \
  -filter_complex "\
[0:v]scale=1280:720,fps=30,setsar=1[a];\
[1:v]scale=1280:720,fps=30,setsar=1[b];\
[2:v]scale=1280:720,fps=30,setsar=1[c];\
[a][b]xfade=transition=fade:duration=0.4:offset=4.6[ab];\
[ab][c]xfade=transition=fade:duration=0.4:offset=9.2[v]" \
  -map "[v]" "${X264[@]}" -crf 25 -an "$VID/teaser.mp4"
ffmpeg -v error -y -i "$VID/teaser.mp4" -vframes 1 -q:v 3 "$VID/teaser.jpg"

# Curated experiments montage: walking + push recovery + terrain
ffmpeg -v error -y \
  -ss 2  -t 12 -i "$SRC/walking.mp4" \
  -ss 2  -t 14 -i "$SRC/walking_push_recovery.mp4" \
  -ss 15 -t 16 -i "$SRC/walking_rough_terrain.mp4" \
  -ss 20 -t 10 -i "$SRC/walking_cast.mp4" \
  -filter_complex "\
[0:v]scale=1280:720,fps=30,setsar=1,fade=t=out:st=11.6:d=0.4[a];\
[1:v]scale=1280:720,fps=30,setsar=1,fade=t=in:st=0:d=0.4,fade=t=out:st=13.6:d=0.4[b];\
[2:v]scale=1280:720,fps=30,setsar=1,fade=t=in:st=0:d=0.4,fade=t=out:st=15.6:d=0.4[c];\
[3:v]scale=1280:720,fps=30,setsar=1,fade=t=in:st=0:d=0.4[d];\
[a][b][c][d]concat=n=4:v=1:a=0[v]" \
  -map "[v]" "${X264[@]}" -crf 24 -an "$VID/experiments.mp4"
ffmpeg -v error -y -ss 6 -i "$VID/experiments.mp4" -vframes 1 -q:v 3 "$VID/experiments.jpg"

du -sh "$OUT" "$VID"/*.mp4 "$IMG"/*.jpg
