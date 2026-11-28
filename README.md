# Office Meltdown

Doom II–style 3D shooter set in an open-space office. Early prototype (v0.1).

**Engine: Godot 4.4** (GDScript, Compatibility renderer) — free, MIT licensed, one project exports to
Windows / macOS / Linux, project files are plain text (great for git across a Windows PC and a Mac),
and Steam is supported through [GodotSteam](https://godotsteam.com/).

## Run it

**Windows, no Godot needed:** download `dist/OfficeMeltdown-windows.zip`, unzip, double-click `OfficeMeltdown.exe`
(unsigned build: Windows SmartScreen may warn — *More info → Run anyway*).

**With Godot (to edit the game):**

1. Download Godot **4.4.1 (standard, not .NET)** from <https://godotengine.org/download> — Windows and macOS builds are a single file, no installer.
2. Open Godot → **Import** → select `project.godot` → **Run** (F5).

First launch imports assets (a few seconds). That's it.

## Controls

| Key | Action |
|---|---|
| W A S D / arrows | move |
| Mouse | look |
| Space | jump |
| Left mouse | shoot (hold to keep firing) |
| Esc | pause menu (RESUME / QUIT) |

## What's in v0.1

- ASCII-art intro → main menu (PLAY / QUIT) → Level 1
- Level 1: one open-space office — desk pods, partitions, pillars, a glass meeting room, a copier corner
- No enemies yet; walk, jump, shoot. Monitors, PCs, phones and copiers can be shot to pieces
- ESC freezes and greys out the game; QUIT exits

## Project layout

```
project.godot              engine config (Compatibility renderer, 1280x720, main scene = intro)
scenes/
  intro.tscn  main_menu.tscn
  levels/level_01.tscn     level root + Player + HUD + PauseMenu
  player/player.tscn       CharacterBody3D, camera, pistol
scripts/
  autoload/game.gd         input map, scene switching, quit
  player/player.gd         movement + mouse look
  weapons/pistol.gd        hitscan weapon, viewmodel, muzzle flash
  props/destructible.gd    monitor / computer / phone / copier (health, debris)
  props/debris.gd
  level/level_01.gd        builds the office from boxes
  ui/                      intro, main menu, HUD, pause menu, ASCII logo, UI helpers
  util/                    Mats (procedural materials), Build (box helpers), Fx, Sfx (synth sounds)
tests/smoke.tscn           automated gameplay smoke test (see below)
assets/fonts/              DejaVu Sans Mono Bold (free licence, see DejaVu-LICENSE.txt)
export_presets.cfg         Windows / macOS / Linux export presets
```

All art and sound is currently procedural (boxes, generated textures, synthesised sounds) — placeholders
until real assets are made.

## Build / export

Editor → **Project → Export** (first time: *Manage Export Templates → Download*), or from a terminal:

```bash
godot --headless --path . --export-release "Windows Desktop"
godot --headless --path . --export-release "macOS"
godot --headless --path . --export-release "Linux"
```

Output goes to `build/` (git-ignored). Notes:

- macOS: set your own `bundle_identifier`; for distribution you need code signing + notarization (Apple Developer account). Unsigned builds run via right-click → Open.
- Windows: the export presets here are untouched defaults; add an icon / company name before release.

## Steam

Plan: add the **GodotSteam** GDExtension (or the prebuilt GodotSteam editor/templates), the Steamworks SDK
redistributables, and a `steam_appid.txt` while developing. Upload the exported Windows / macOS / Linux
builds as depots with SteamPipe. Nothing Steam-specific is wired in yet.

## Tests

```bash
godot --rendering-driver opengl3 --path . res://tests/smoke.tscn   # needs a display (xvfb on CI)
```

Walks, jumps, shoots a wall and a monitor, destroys props, opens the pause menu; exits non-zero on failure.
Set `SHOT_DIR=/some/dir` to also save screenshots.
