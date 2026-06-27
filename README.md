# Protect the City

A top-down tower-defense and RTS-economy vertical slice built with Godot 4.7 and typed GDScript.

## Run

Open `project.godot` in Godot 4.7 and press **F6**, or run:

```sh
godot --path .
```

## Controls

- Left-click or drag: select workers and inspect buildings
- Right-click: move selected workers or gather from trees/mines
- WASD / arrow keys: pan the camera
- Two-finger touchpad drag: pan the camera
- Touchpad pinch: zoom
- Mouse wheel: zoom
- Middle-mouse drag: pan
- Space: tactical pause
- 1 / 2: normal or double speed
- Escape: cancel placement or open the pause menu

## Tests

```sh
godot --headless --editor --path . --quit
godot --headless --path . --script res://tests/test_runner.gd
```

The import pass registers the typed GDScript classes on a fresh checkout. The test runner then covers the resource bank, data catalog, map content, worker pathfinding/gathering/depletion/death, tower construction/upgrades/targeting, economy placement/repair, raider targeting, pause behavior, defeat, victory, and restart cleanup.

## Assets

The game uses CC0 artwork and audio from Kenney:

- Medieval RTS
- UI Pack - Adventure
- Cursor Pack
- RPG Audio
- UI Audio

Original archives are retained in `assets/source/kenney/`, selected runtime assets are under `assets/kenney/`, and the supplied license text is under `assets/licenses/`.
