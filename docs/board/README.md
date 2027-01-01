# Design board

Open `index.html` from disk. It shows screens, HUD frames, monsters, areas, skills and weapon poses.
Tracking state lives in `status.js` (edit by hand). Notes typed in the page stay in that browser; use the export button to share them.

Rebuild after art, content or UI changes, from the repository root, with `APPDATA` pointed at a throwaway folder (`capture_screens.gd` needs a copy of a save there):

```
godot --path . --rendering-driver opengl3 -s res://tools/board/dump_board_data.gd -- <repo>/docs/board
godot --path . --rendering-driver opengl3 --resolution 1920x1080 -s res://tools/board/capture_screens.gd -- <repo>/docs/board/img/screens
python tools/board/make_board.py
```
