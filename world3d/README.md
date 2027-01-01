# 솔바람 언덕

Three.js로 처음부터 만드는 3D 탐험 액션 RPG입니다. 상위 폴더의 2D 게임과는 코드를 공유하지 않습니다.

## 실행

```bash
python3 -m http.server 8000
```

저장소 루트에서 실행한 뒤 `http://localhost:8000/world3d/`를 엽니다. 느린 기기에서는 주소 끝에 `?q=low`를 붙입니다.

## 구성

| 파일 | 내용 |
| --- | --- |
| `js/world.js` | 지형, 돌 광장, 풀과 꽃, 나무, 연못, 충돌 |
| `js/actors.js` | 주인공, 길잡이, 몬스터 모형과 동작 |
| `js/main.js` | 조작, 전투, 이야기, 낮과 밤, 화면 표시, 저장 |
| `js/post.js` | 심도(미니어처 느낌), 빛 번짐, 색 보정 |

`tools/pack_world3d.py`는 전체를 HTML 한 장으로 묶습니다(esbuild 필요).

외부 자료: three.js(MIT), Galmuri 글꼴(OFL). 라이선스는 `vendor/`와 `fonts/`에 있습니다.
