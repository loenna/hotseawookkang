# 매새깡.GG

매새깡.GG 미니게임 포털과 Godot 게임 프로젝트입니다.

- 웹사이트: `site/` — 홈, 방명록, 미니게임 탭으로 구성합니다.
- Godot 4.7 표준 프로젝트: `godot/`
- 현재 등록된 게임: SHRIMP SHOT (`godot/scenes/main.tscn`, `godot/scripts/game.gd`)

SHRIMP SHOT은 도형으로 만든 3D 캐주얼 게임으로, 드래그 조준과 발사, 점수, 봉지 진행도·축소, TIME SHRIMP, 60초 라운드를 포함합니다. 웹 빌드는 `site/game/`에 내보내고, 웹페이지의 게임 목록에서 실행합니다.

### Difficulty progression
Each completed bag adds another movement axis to the next bag: horizontal first, then vertical, then depth. Movement speed increases in later stages.

## Godot Web export
The Web preset exports `site/game/index.html` and its runtime files to `site/game/`. Thread support and mobile texture compression are disabled for static hosting and the current GL Compatibility setup.

The Godot HUD uses the bundled Noto Sans KR font at `godot/fonts/NotoSansKR-VF.ttf` so Korean text renders in browser builds. Its SIL Open Font License is included beside it as `godot/fonts/OFL.txt`.

### Firebase accounts and leaderboard (deferred)
Firebase sign-in and score saving are postponed. The current website does not load the Firebase client script. Existing setup notes, client code, and Firestore rules are scaffolding for a later milestone; see [FIREBASE_SETUP.md](FIREBASE_SETUP.md).

To rebuild after changing the game, open `godot/` in Godot 4.7.2 and export the `Web` preset, or run:

```powershell
& 'D:\Godot\Godot_v4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'D:\Project_MSK\godot' --export-release Web '../site/game/index.html'
```
