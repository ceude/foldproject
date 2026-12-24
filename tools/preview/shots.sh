#!/bin/bash
# Draws the screens: tools/preview/shots.sh <work folder> <scale> <languages...>. The work folder needs fonts/, icons/ and shoot.js.
export PATH=/opt/swift-dl/usr/bin:$PATH; cd "$(dirname "$0")/../.." ; W=$1; K=$2; shift 2; mkdir -p "$W/shots/img"
python3 tools/strings/build.py "$W/words.json"
swift build -c release --product preview --scratch-path "$W/rel" 2>&1 | grep -E "^/.*error" | sort -u | cut -c1-240
for l in "$@"; do for p in 0 1 2 3; do PART=$p PARTS=4 "$W/rel/release/preview" "$W/fonts" "$W/icons" "$W/words.json" "$W/shots" "$l" > "$W/shots/$l$p.log" & done; wait; done
for l in "$@"; do sort -u "$W"/shots/$l?.log | grep -vE "small target (toggle|bookmark)" ; done
node "$W/shoot.js" "$W/shots" "$K" $(cd "$W/shots"; find . -name "*.html" -newer "$W/words.json" | sed "s/.html//; s/^..//")
