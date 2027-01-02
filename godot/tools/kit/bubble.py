"""길동무가 반길 때 뜨는 하트 말풍선. MalloyTheDev/aseprite-mcp에 보낼 도구 부름 목록을 만든다. 실행: python3 bubble.py 작업폴더"""
import json, sys
from pathlib import Path
W = Path(sys.argv[1]); f = 'bubble.aseprite'; L = {'o': '#3a1e18', 'w': '#fffaf0', 's': '#e8d4b8', 'r': '#e84858', 'd': '#a82840', 'h': '#ffb0b8'}
box = ['..oooooooooooo..', '.owwwwwwwwwwwwo.'] + ['owwwwwwwwwwwwwwo'] * 9 + ['osswwwwwwwwwwsso', '.osssssssssssso.', '..ooooowwooooo..', '......owwo......', '.......oo.......']
heart = ['.rr...rr.', 'rhhr.rrrr', 'rhrrrrrrr', 'rrrrrrrrd', '.rrrrrrd.', '..rrrrd..', '...rrd...', '....d....']; small = ['.rr.rr.', 'rhrrrrr', 'rrrrrrd', '.rrrrd.', '..rrd..', '...d...']
assert len({len(r) for r in box}) == 1 and len({len(r) for r in heart}) == 1 and len({len(r) for r in small}) == 1
c = [['create_sprite', dict(filename=f, width=24, height=24, overwrite=True)]]
for i in range(8): # 통 튀어나와서 하트가 두근거린다
    if i: c.append(['add_frame', dict(filename=f, duration_ms=90)])
    y = [5, 2, 1, 2, 3, 2, 2, 3][i]; c.append(['draw_pixel_map', dict(filename=f, rows=box, legend=L, x=4, y=y, frame=i + 1)]); h, x, v = (heart, 7, 3) if i % 4 in (1, 2) else (small, 8, 4); c.append(['draw_pixel_map', dict(filename=f, rows=h, legend=L, x=x, y=y + v, frame=i + 1)])
c += [['set_all_frame_durations', dict(filename=f, duration_ms=90)], ['add_tag', dict(filename=f, name='love', from_frame=1, to_frame=8)], ['validate_loop', dict(filename=f, tag='love')], ['validate_sprite_for_game_export', dict(filename=f, expected_width=24, expected_height=24, min_frames=8, required_tags=['love'], require_transparent_background=True)], ['export_spritesheet', dict(filename=f, output='bubble.png', sheet_type='horizontal', overwrite=True)]]
json.dump(c, open(W / 'bubble.json', 'w'))
