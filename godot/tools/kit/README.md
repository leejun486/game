# 공개 도구 열 가지를 이 게임에 쓴 방법

| 도구 | 쓴 곳 |
| --- | --- |
| codixel (MIT) | 길동무의 숨쉬기, 걷기, 뛰기 뼈대 (`pets_rig.js`), 아이콘 외곽선과 마무리 (`finish.js`) |
| pixel-asset-gen (MIT) | 몬스터가 떨어뜨리는 금화와 보석 |
| Texel Studio (자체 라이선스, 결과물은 만든 사람 것) | 요리 그림 일곱 장 (`dishes.py`). 안에 든 AI 화가는 부르지 않고 붓 도구만 썼다 |
| diivi/aseprite-mcp (MIT) | 춤출 때의 음표 (`notes.py`) |
| MalloyTheDev/aseprite-mcp (MIT) | 길동무의 하트 말풍선 (`bubble.py`) |
| Pixelorama (MIT) | 층이 나뉜 `icons/*.ora`를 읽어 `art/gear.png`, `art/items.png`로 내보내기 |
| nb3-pixel-character-craft (그림 CC0, 코드 MIT) | 고양이, 강아지, 돼지 원본 그림과 걸음 검수 |
| spritecast (MIT) | 몸짓 동작(Quaternius UAL, CC0)과 도트 효과 13가지(PVFX Foundry, CC0) |
| Picxel (GPL-3.0, 도구로만 실행) | 주인공이 든 무기를 64칸 아이콘으로 옮기기 (`weapons.py`) |
| pixel-cat (MIT) | 몸짓 고르기 단추 그림 |
| gorest spritesheet generator (MIT) | 몸짓과 길동무 그림이 칸 밖으로 잘리지 않았는지 검사 (`check.sh`) |

도구는 저장소에 넣지 않고 `fetch.sh`로 확인한 판을 받아 쓴다. 게임을 실행하는 데는 필요 없다.
Aseprite는 공개 소스를 직접 빌드해 그림을 만들 때만 썼고, 실행파일은 나누어 주지 않는다.

순서: `fetch.sh` → `kit.py 받은폴더 작업폴더 pets px` → `notes.py`, `bubble.py`와 `callmcp.py` → `kit.py … note` → `weapons.py` → `dishes.py` → `icons.py` → `check.sh`

아이콘을 손으로 고치려면 Pixelorama에서 `icons/gear.ora`, `icons/items.ora`를 열어 고친 뒤 PNG로 내보내면 된다.
