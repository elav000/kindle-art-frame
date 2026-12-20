#!/bin/bash
set -euo pipefail

usage() {
    printf 'Usage: %s PHOTO [portrait|landscape]\n' "${0##*/}" >&2
}

if [[ $# -lt 1 || $# -gt 2 ]]; then
    usage
    exit 1
fi

input=$1
orientation=${2:-portrait}

case "$orientation" in
    portrait)  size=1072x1448 ;;
    landscape) size=1448x1072 ;;
    *) usage; exit 1 ;;
esac

if ! command -v magick >/dev/null 2>&1; then
    echo 'ImageMagick is required. Install it with: brew install imagemagick' >&2
    exit 1
fi

if [[ ! -f "$input" ]]; then
    printf 'File not found: %s\n' "$input" >&2
    exit 1
fi

# Use absolute paths to handle filenames beginning with a dash.
dir=$(cd -- "$(dirname -- "$input")" && pwd)
name=$(basename -- "$input")
stem=${name%.*}
output="$dir/$stem-kindle-$orientation.png"

magick "$dir/$name" \
    -auto-orient \
    -resize "${size}^" \
    -gravity center \
    -extent "$size" \
    -background white -alpha remove -alpha off \
    -colorspace Gray \
    -dither FloydSteinberg \
    -posterize 16 \
    -depth 8 \
    -define png:color-type=0 \
    "$output"

printf 'Saved: %s\n' "$output"
