# 솔바람 언덕 (Godot 4.8)

3D 배경 위에 8방향 도트 캐릭터를 세운 HD-2.5D 액션 RPG입니다.

## 실행

1. [Godot 4.8](https://godotengine.org/download)을 엽니다.
2. **가져오기**에서 이 폴더의 `project.godot`을 고릅니다.
3. F5를 누릅니다. 장면은 실행할 때 코드로 만들어지므로 편집기 화면은 비어 보입니다.

## 조작

WASD 이동, Shift 구르기, 왼쪽 클릭 공격, Space 가까운 적 공격, Q·R·T 기술, E 대화·채집·쓰다듬기, 1 물약, 2 요리 먹기, I 가방, C 장비, V 몸짓, B 길동무 바꾸기, F2 계절·F3 날씨 바꿔 보기, X 거절·닫기, F·G 또는 휠 버튼 드래그로 시점 회전, F1 안내, F11 전체 화면

## 진행 순서

1. 여관 주인 보리에게 수프를 받는다.
2. (부탁) 꼬마 소리의 양 세 마리를 찾아 쓰다듬는다.
3. (부탁) 상인 달래에게 줄 바람풀 다섯 포기를 못 둘레에서 캔다.
   (부탁) 보리에게 낚싯대를 받아 피라미를 낚고, 마을 모닥불에서 꼬치를 구워다 준다.
4. 서쪽 광장의 마루에게 수프를 전하고 표식석 두 개를 읽는다.
5. 남쪽 솔숲의 버섯돌이, 북쪽 등성이의 멧돼지를 물리친다.
6. 보스 바람뿔을 쓰러뜨리고 마루에게 돌아간다.
7. (부탁) 길가 등불, 편지 배달, 숨바꼭질, 수프 나르기, 큰 물고기, 가게 요리, 돌비늘. 모두 마치면 보리가 마을 잔치를 연다. 마을 게시판에는 날마다 새 쪽지가 붙는다.

## 구성

| 위치 | 내용 |
| --- | --- |
| `scripts/game.gd` | 조작, 전투, 이야기, 시점, 낮과 밤, 저장 |
| `scripts/world.gd` | 광장, 지붕, 연못, 나무, 풀과 꽃, 충돌 |
| `scripts/village.gd` | 솔마루 마을의 집, 가게, 대장간, 양 우리 |
| `scripts/folk.gd` | 주민 8명과 동물, 처음 부탁 세 가지 |
| `scripts/favors.gd` | 나머지 부탁 일곱 가지, 마을 게시판, 마을 잔치 |
| `scripts/craft.gd` | 낚시, 요리, 텃밭, 가방, 요리 효과 |
| `art/hero*_f.webp` | 낚시 동작, 눈 깜박임, 두리번 (`tools/paint_rig.py`). 숨쉬기는 `shaders/sprite.gdshader`의 `breathe`와 `actor.gd`의 `breathe`, `idle` |
| `tools/paint_folk.py` | 마을 사람 여덟 명의 그림(눈 깜박임, 말하는 입, 손짓)을 만든다 |
| `scripts/boss.gd` | 보스 바람뿔 |
| `scripts/heroes.gd` | 고를 수 있는 캐릭터 8명의 능력치, 공격, 기술 |
| `scripts/deep.gd` | 옛 물길 골짜기의 돌문과 수도교, 고대 수로 던전(평면도, 수문, 상자, 빛) |
| `scripts/foes.gd` | 수로와 뿌리숲 몬스터 8종의 행동, 날아오는 것, 포자, 솟는 뿌리 |
| `scripts/turtle.gd` | 둘째 장 보스 돌거북 (`boss.gd`를 이어받음) |
| `scripts/place.gd` | 바깥 지도에서 떨어진 지역(수로, 뿌리숲)의 공통 모양 |
| `scripts/grove.gd` | 속 빈 거목과 천년 뿌리숲(빛 씨앗, 꽃등, 가시덤불, 상자). 지형은 `tools/bake_grove.py`가 굽는다 |
| `scripts/treant.gd` | 셋째 장 보스 천년고목 (`boss.gd`를 이어받음) |
| `scripts/gear.gd` | 장비 21종, 대장간과 가게, 장비 화면 |
| `scripts/weather.gd` | 사계절, 날씨 8가지, 비·눈·꽃잎·낙엽 |
| `scripts/sfx.gd` | 효과음과 자연의 소리 |
| `scripts/music.gd` | 장소와 시간에 따른 배경음악 |
| `scripts/hud.gd` | 체력, 목표, 지도, 기술, 대화 화면 |
| `scripts/actor.gd` | 8방향 도트 캐릭터 |
| `shaders/` | 풀, 잎, 돌, 땅, 물, 캐릭터, 색 보정 |
| `tools/` | 그림과 지형을 만드는 Python 도구(numpy, pillow 필요) |

`tools`의 순서는 `bake_sprites.py` → `bake_art.py`이고, 지형은 `bake_world.py`, 소리는 `bake_audio.py`(ffmpeg 필요), 고를 수 있는 캐릭터는 `bake_characters.py`입니다. 음원 출처는 [sound/CREDITS.md](sound/CREDITS.md)에 있습니다. 몸짓, 길동무, 아이콘에 쓴 공개 도구 열 가지는 [tools/kit/README.md](tools/kit/README.md)에 정리했습니다.

## 검사

```bash
godot --path godot -- --autotest
```

첫 장을 실제 키 입력으로 끝까지 진행하며 확인합니다.

글꼴은 Galmuri(OFL)이며 라이선스는 `fonts/`에 있습니다.
