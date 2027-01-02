#!/bin/bash
# 그림 검수. gorest 도구는 칸 가장자리에 닿아 잘린 그림을, nb3 도구는 걸을 때 발이 뜨거나 머리가 떨리는지를 본다.
# 실행: bash check.sh 받은폴더 작업폴더
cd "$(dirname "$0")/../.."; mkdir -p "$2"; G=$(ls -d "$1"/NO6KIKO_*); N=$(ls -d "$1"/cayden970207_*)
python3 - "$2" <<'P'
import glob, sys
from pathlib import Path
from PIL import Image
for p in sorted(glob.glob('art/hero*_e.webp')) + sorted(glob.glob('art/pet_?.webp')):
    im = Image.open(p).convert('RGBA'); im.resize((im.width // 2, im.height // 2)).save(f'{sys.argv[1]}/{Path(p).stem}.png')
for h in ['hero'] + [f'hero_{i}' for i in range(1, 8)]:
    a = Image.open(f'art/{h}.webp').convert('RGBA'); c = a.height // 8; o = Image.new('RGBA', (c * 6, c)); [o.paste(a.crop(((2 + k) * c, 2 * c, (3 + k) * c, 3 * c)), (k * c, 0)) for k in range(6)]; o.resize((792, 132)).save(f'{sys.argv[1]}/{h}_run.png')
P
for f in "$2"/hero*_e.png "$2"/pet_?.png; do b=$(basename $f .png); c=10; [[ $b = pet* ]] && c=18
  if python3 "$G/scripts/normalize_spritesheet.py" --input $f --output "$2/o.png" --image-href x --columns $c --rows 8 --force-proportional-grid --source-edge-threshold 0 --safe-padding 1 --manifest-out "$2/$b.json" > "$2/$b.log" 2>&1; then echo "가장자리 통과 $b"; else echo "가장자리 실패 $b: $(tail -1 "$2/$b.log" | cut -c1-200)"; fi; done
for f in "$2"/hero*_run.png; do python3 "$N/tools/stabilize_strip.py" --input $f --output "$2/o.png" 2>/dev/null | grep -E "floatingFoot|hatTip|torsoCx" | tr -d ' \n' | sed "s/^/걸음 $(basename $f _run.png) /"; echo; done
