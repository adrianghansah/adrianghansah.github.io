#!/usr/bin/env bash
# Re-encodes raw CDC 2023 co-design media into web-sized assets under static/.
# Usage: tools/build_media.sh path/to/cdc_2023
set -euo pipefail

SRC="${1:?usage: tools/build_media.sh path/to/cdc_2023}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/static"
VID="$OUT/videos"
IMG="$OUT/images"
mkdir -p "$VID" "$IMG"

X264=(-c:v libx264 -preset slow -pix_fmt yuv420p -movflags +faststart)
COLLAGE="Collage_10_ADAM_2D_highlights_afterCDCsubmission (1).mp4"
TALK="CDC 2023_ Humanoid Robot Co-Design.mp4"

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

eps_img() {
  local eps="$1" name="$2" width="${3:-1200}"
  local tmp
  tmp="$(mktemp -d)"
  # Ghostscript rasterizes EPS reliably; ImageMagick alone can choke on some files.
  # -dEPSCrop uses the EPS BoundingBox so we don't get a blank letter-page canvas.
  gs -q -dSAFER -dBATCH -dNOPAUSE -dEPSCrop -sDEVICE=png16m -r200 \
    -sOutputFile="$tmp/page.png" "$SRC/$eps"
  ffmpeg -v error -y -i "$tmp/page.png" \
    -vf "scale='min($width,iw)':-2,format=yuvj420p" -q:v 3 "$IMG/$name.jpg"
  rm -rf "$tmp"
}

img() {
  ffmpeg -v error -y -i "$SRC/$1" \
    -vf "scale='min($3,iw)':-2,format=yuvj420p" -q:v 3 "$IMG/$2.jpg"
}

# Figures
pdf_img hero.pdf                  overview     1600
pdf_img ADAM.pdf                  adam_cad     900
pdf_img VirtualLinks1.pdf         virtual_links 1100
img gaittiles2.png                gait_tiles   1800
# model_compare.jpg is cropped from Fig. 3 of arXiv:2308.10962 (keep full point feet).
img phase_plot.png                phase        1100
eps_img convergence_new.eps       convergence  1200
eps_img converged_lengths.eps     lengths      1100

# Social / hero still from the ADAM hardware photo
ffmpeg -v error -y -i "$SRC/humanoid_front_page.jpg" \
  -vf "scale=1400:-2,format=yuvj420p" -q:v 3 "$IMG/hero.jpg"
ffmpeg -v error -y -i "$IMG/hero.jpg" \
  -vf "scale=1200:630:force_original_aspect_ratio=decrease,pad=1200:630:(ow-iw)/2:(oh-ih)/2:white" \
  -q:v 3 "$IMG/social.jpg"

# Clips from the post-submission highlights collage
clip "$COLLAGE" 1   10  walking   3
clip "$COLLAGE" 24  12  robustness 4
# Method diagram excerpt from the talk video
clip "$TALK"    28   8  method_slide 2

# Teaser: walking → robustness (push visible)
ffmpeg -v error -y \
  -ss 1  -t 5 -i "$SRC/$COLLAGE" \
  -ss 26 -t 6 -i "$SRC/$COLLAGE" \
  -filter_complex "\
[0:v]scale=1280:720,fps=30,setsar=1,fade=t=out:st=4.6:d=0.4[a];\
[1:v]scale=1280:720,fps=30,setsar=1,fade=t=in:st=0:d=0.4[b];\
[a][b]concat=n=2:v=1:a=0[v]" \
  -map "[v]" "${X264[@]}" -crf 25 -an "$VID/teaser.mp4"
ffmpeg -v error -y -ss 2 -i "$VID/teaser.mp4" -vframes 1 -q:v 3 "$VID/teaser.jpg"

# Full highlights reel with sound
ffmpeg -v error -y -i "$SRC/$COLLAGE" \
  -vf "scale=1280:-2,fps=30" "${X264[@]}" -crf 25 -c:a aac -b:a 96k "$VID/experiments.mp4"
ffmpeg -v error -y -ss 3 -i "$VID/experiments.mp4" -vframes 1 -q:v 3 "$VID/experiments.jpg"

du -sh "$OUT" "$VID"/*.mp4 "$IMG"/*.jpg
