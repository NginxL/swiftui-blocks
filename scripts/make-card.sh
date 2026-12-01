#!/bin/sh
# Turns the animated preview of a component into the still image its page
# shows when it is shared: the middle frame, at its own size, centred on a
# 1200×630 card. The middle skips the first frames, which can be blank while
# a demo starts. A "previewCardFrame" in the component's metadata picks
# another frame, for a preview whose middle falls between two loops.
set -eu

if [ "$#" -ne 2 ]; then
  echo "Usage: scripts/make-card.sh <preview.webp> <output.jpg>" >&2
  exit 2
fi

preview=$1
output=$2
info=$(webpmux -info "$preview")
frames=$(printf '%s\n' "$info" | sed -n 's/^Number of frames: *//p')
case $frames in
  '' | *[!0-9]*)
    echo "make-card.sh: cannot count the frames of $preview" >&2
    exit 1
    ;;
esac
middle=$(( frames / 2 ))
meta="${preview%.webp}.meta.json"
if [ -f "$meta" ]; then
  chosen=$(node -e 'const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); if (m.previewCardFrame !== undefined) process.stdout.write(String(m.previewCardFrame));' "$meta")
  if [ -n "$chosen" ]; then
    if [ "$chosen" -ge "$frames" ]; then
      echo "make-card.sh: previewCardFrame $chosen is past the $frames frames of $preview" >&2
      exit 1
    fi
    middle=$chosen
  fi
fi
frame=$(mktemp -d)
trap 'rm -rf "$frame"' EXIT

# Two steps, because ffmpeg composes an animated WebP over a background as blank frames.
ffmpeg -y -loglevel error -i "$preview" -vf "select=eq(n\,$middle)" -frames:v 1 "$frame/frame.png"
ffmpeg -y -loglevel error -i "$frame/frame.png" \
  -vf "scale=-2:'min(ih,580)':flags=lanczos,pad=1200:630:(ow-iw)/2:(oh-ih)/2:color=0x0b0b0c" \
  -q:v 3 "$output"
node "$(dirname "$0")/stamp-card.mjs" "$preview" "$output"
