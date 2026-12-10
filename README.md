# 매새깡.GG

매새깡.GG 미니게임 포털과 Godot 게임 프로젝트입니다.

- 웹사이트: `site/` — 홈, 방명록, 미니게임 탭으로 구성합니다.
- Godot 4.7 표준 프로젝트는 `games/` 아래 게임별 폴더에 둡니다.
- 등록된 게임: SHRIMP SHOT (`games/shrimp-shot/`) 및 너의 운빨을 증명해라 (`games/luck-proof/`)

SHRIMP SHOT은 도형으로 만든 3D 캐주얼 게임으로, 드래그 조준과 발사, 점수, 봉지 진행도·축소, TIME SHRIMP, 60초 라운드를 포함합니다. 웹 빌드는 각각 `site/games/shrimp-shot/`, `site/games/luck-proof/`에 내보내며 웹페이지 미니게임 목록에서 실행합니다. 운빨 게임은 두 컵 중 간식이 든 컵을 고르는 2D 연속 도전 게임으로, 연속 성공 확률을 표시합니다.

### Difficulty progression
Each completed bag adds another movement axis to the next bag: horizontal first, then vertical, then depth. Movement speed increases in later stages.

## Godot Web export
The Web preset exports SHRIMP SHOT to `site/games/shrimp-shot/`. Thread support and mobile texture compression are disabled for static hosting and the current GL Compatibility setup.

The Godot HUD uses the bundled Noto Sans KR font at `games/shrimp-shot/fonts/NotoSansKR-VF.ttf` so Korean text renders in browser builds. Its SIL Open Font License is included beside it as `games/shrimp-shot/fonts/OFL.txt`.

### Firebase accounts and leaderboards
The portal includes Google sign-in, nickname setup, and separate top-ten lists for SHRIMP SHOT and the luck game. SHRIMP SHOT saves a player's best score; the luck game saves the best consecutive streak and its cumulative probability. Firebase project setup instructions are in [FIREBASE_SETUP.md](FIREBASE_SETUP.md). The browser sends results directly to Firestore, so trusted server-side score verification is not included.

To rebuild after changing the game, open `games/shrimp-shot/` in Godot 4.7.2 and export the `Web` preset, or run:

```powershell
& 'D:\Godot\Godot_v4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'D:\Project_MSK\games\shrimp-shot' --export-release Web '../../site/games/shrimp-shot/index.html'
```


### 운빨 게임 웹 내보내기

`games/luck-proof/` 프로젝트를 Godot 4.7.2에서 열고 Web 프리셋을 내보냅니다. 내보내기 대상은 `site/games/luck-proof/index.html`입니다.


### 폴더 구성

- `games/shrimp-shot/`: SHRIMP SHOT Godot 프로젝트
- `games/luck-proof/`: 너의 운빨을 증명해라 Godot 프로젝트
- `site/games/shrimp-shot/`: SHRIMP SHOT 웹 빌드
- `site/games/luck-proof/`: 운빨 게임 웹 빌드
