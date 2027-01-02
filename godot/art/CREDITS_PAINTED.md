# AI로 그린 캐릭터 그림

`tools/painted/haeon_*.webp`는 이 게임의 주인공 해온을 Canva의 그림 생성 AI로 그린 시트입니다. 인물과 옷은 이 게임에서 새로 정한 것이고, 자세는 직접 만든 뼈대 그림을 참고로 주었습니다.
`tools/paint_hero.py`가 시트를 잘라 `hero.webp`, `hero_a.webp`, `portrait.png`를 만들고, 걷기는 선 그림의 다리를 관절로 움직여 만듭니다.

`tools/painted`의 raon, mir, hanui, geuru, danbi, bawi, yeoul `_turn`, `_up`, `_cut` 그림은 Google Gemini 앱의 이미지 생성으로 만들었다.
