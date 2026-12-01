#!/usr/bin/env bash
# Run the playtest bot (tools/playtest.gd) and record it as a scrubbable MP4 with a
# chapter per node: <out_dir>/playtest.mp4, plus the bot's screenshots and report.
# Usage: scripts/playtest_video.sh <out_dir> [seed]
# Needs xvfb-run and ffmpeg. Godot's Movie Maker renders at a fixed 30 fps of game
# time, so the video is smooth however slow the machine is (the bot plays at 2.5x).
set -euo pipefail
cd "$(dirname "$0")/.."
out="$(realpath -m "${1:?usage: scripts/playtest_video.sh <out_dir> [seed]}")"
seed="${2:-7}"
fps=30
mkdir -p "$out"
rm -f "$out/raw.avi" "$out/playtest.mp4" "$out/chapters.json"
xvfb-run -a -s "-screen 0 540x960x24" godot --path . --rendering-driver opengl3 \
	--resolution 540x960 --write-movie "$out/raw.avi" --fixed-fps "$fps" \
	-s tools/playtest.gd -- "$out" "$seed" video | grep '^PT:' || true
[ -s "$out/raw.avi" ] || { echo "no video was written" >&2; exit 1; }
# Chapters: Movie Maker writes one video frame per drawn frame.
python3 - "$out" "$fps" <<'PY'
import json, sys
out, fps = sys.argv[1], int(sys.argv[2])
c = json.load(open(f"{out}/chapters.json"))
marks = c["chapters"] + [[c["frames"], "end"]]
with open(f"{out}/chapters.txt", "w") as f:
    f.write(";FFMETADATA1\ntitle=Meerkit playtest\n")
    for (a, title), (b, _) in zip(marks, marks[1:]):
        f.write(f"[CHAPTER]\nTIMEBASE=1/{fps}\nSTART={a}\nEND={max(b - 1, a)}\ntitle={title}\n")
PY
ffmpeg -loglevel error -y -i "$out/raw.avi" -i "$out/chapters.txt" -map_metadata 1 -map_chapters 1 \
	-c:v libx264 -preset veryfast -crf 28 -pix_fmt yuv420p -an -movflags +faststart "$out/playtest.mp4"
rm -f "$out/raw.avi"
ls -la "$out/playtest.mp4"
