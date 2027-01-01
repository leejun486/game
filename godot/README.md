# 솔바람 언덕 (Godot 4.8)

3D 배경 위에 8방향 도트 캐릭터를 세운 HD-2.5D 액션 RPG입니다.

## 실행

1. [Godot 4.8](https://godotengine.org/download)을 엽니다.
2. **가져오기**에서 이 폴더의 `project.godot`을 고릅니다.
3. F5를 누릅니다. 장면은 실행할 때 코드로 만들어지므로 편집기 화면은 비어 보입니다.

## 조작

WASD 이동, Shift 구르기, 왼쪽 클릭 공격, Space 가까운 적 공격, Q·R·T 기술, E 상호작용, 오른쪽 드래그 시점 회전, F1 안내, F11 전체 화면

## 구성

| 위치 | 내용 |
| --- | --- |
| `scripts/game.gd` | 조작, 전투, 이야기, 시점, 낮과 밤, 저장 |
| `scripts/world.gd` | 광장, 지붕, 연못, 나무, 풀과 꽃, 충돌 |
| `scripts/hud.gd` | 체력, 목표, 지도, 기술, 대화 화면 |
| `scripts/actor.gd` | 8방향 도트 캐릭터 |
| `shaders/` | 풀, 잎, 돌, 땅, 물, 캐릭터, 색 보정 |
| `tools/` | 그림과 지형을 만드는 Python 도구(numpy, pillow 필요) |

`tools`의 순서는 `bake_sprites.py` → `bake_art.py`이고, 지형은 `bake_world.py`입니다.

## 검사

```bash
godot --path godot -- --autotest
```

첫 장을 실제 키 입력으로 끝까지 진행하며 확인합니다.

글꼴은 Galmuri(OFL)이며 라이선스는 `fonts/`에 있습니다.
