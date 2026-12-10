# Project MSK

SHRIMP SHOT mini-game website and Godot project.

- Website: site/
- Godot 4.7 standard project: godot/
- Main game scene: godot/scenes/main.tscn
- Main gameplay script: godot/scripts/game.gd

The first 3D prototype uses primitive geometry and includes drag-to-aim shooting, score, bag progress/shrinking, TIME SHRIMP, and a 60-second round. The Godot Web build is exported to `site/game/`, which is loaded by the website iframe.

### Difficulty progression
Each completed bag adds another movement axis to the next bag: horizontal first, then vertical, then depth. Movement speed increases in later stages.

## Godot Web export
The Web preset exports `site/game/index.html` and its runtime files to `site/game/`. Thread support and mobile texture compression are disabled for static hosting and the current GL Compatibility setup.

The Godot HUD uses the bundled Noto Sans KR font at `godot/fonts/NotoSansKR-VF.ttf` so Korean text renders in browser builds. Its SIL Open Font License is included beside it as `godot/fonts/OFL.txt`.

To rebuild after changing the game, open `godot/` in Godot 4.7.2 and export the `Web` preset, or run:

```powershell
& 'D:\Godot\Godot_v4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe' --headless --path 'D:\Project_MSK\godot' --export-release Web '../site/game/index.html'
```
