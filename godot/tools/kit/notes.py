"""춤출 때 떠오르는 음표와 말풍선을 Aseprite MCP로 그린다. MCP 도구 부름 목록(json)을 만든다. 실행: python3 notes.py 작업폴더"""
import json, sys
from pathlib import Path
W = Path(sys.argv[1]); f = str(W / 'note.aseprite')
note = ['....AAAA.', '....ABBA.', '....ABACA', '....ABAAA', '....ABA..', '....ABA..', '.AAAABA..', 'ABBBABA..', 'ABCBBBA..', 'ABBBBA...', '.AAAA....']; pair = ['...AAAAAAAA', '...ABBBBBBA', '...ABCCCCBA', '...ABAAAABA', '...ABA..ABA', '...ABA..ABA', '.AAABAAAABA', 'ABBBBABBBBA', 'ABCBBABCBBA', '.AAAA..AAAA']
calls = [['create_canvas', dict(width=48, height=48, filename=f, overwrite=True)], ['add_layer', dict(filename=f, layer_name='one')], ['add_layer', dict(filename=f, layer_name='two')], ['add_frames', dict(filename=f, count=7, duration_ms=90)], ['set_frame_duration_all', dict(filename=f, duration_ms=90)]]; import math
for i in range(8): # 번갈아 떠오르며 좌우로 흔들린다
    for layer, art, col, ph, x0 in (('one', note, dict(A='#3a1a4c', B='#ffd35a', C='#fff6c8'), 0, 6), ('two', pair, dict(A='#1c2a58', B='#7cd8ff', C='#e4fbff'), 4, 26)):
        t = ((i + ph) % 8) / 8; calls.append(['draw_rows', dict(filename=f, layer_name=layer, frame_index=i + 1, x=int(x0 + 4 * math.sin(t * math.tau)), y=int(34 - 32 * t), rows=art, legend=col)])
        if t > .7: calls.append(['set_cel_opacity', dict(filename=f, layer_name=layer, frame_index=i + 1, opacity=255 if t < .8 else 150)])
calls += [['set_tag', dict(filename=f, name='dance', from_frame=1, to_frame=8)], ['lint_sprite', dict(filename=f, frame_index=1)], ['audit_animation', dict(filename=f, start_frame=1, end_frame=8)], ['check_loop_continuity', dict(filename=f, tag='dance')], ['export_spritesheet', dict(filename=f, output_filename=str(W / 'note.png'), sheet_type='horizontal')]]
json.dump(calls, open(W / 'note.json', 'w'))
