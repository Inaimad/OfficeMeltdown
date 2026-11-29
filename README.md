# Office Meltdown

Doom II–style 3D shooter set in an open-space office. Early prototype (v0.9.1, **Doom-look prototype branch**).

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
| Left mouse | shoot (pistol: hold to keep firing; shotgun: one blast per click, pump action) |
| Right mouse (hold) | aim down the sights: bullets go where you aim, slight zoom, crosshair fades; you only walk while aiming |
| R | reload (pistol 17 + reserve, shotgun 8 shells loaded one by one; click interrupts) |
| E | use what you look at: open / close doors, flush toilets, turn taps, buy a drink, call and ride the lifts, **talk to people**, start work at your desk |
| 1 / 2 / 0 / mouse wheel | pistol / shotgun / grenade |
| Esc | pause menu (RESUME / QUIT) |

## Doom-look prototype (this branch)

This branch (`claude/doom-look-prototype`) tries out a Doom II-like picture on top of the same game:

- **Chunky pixels** (about 200 rows, like 320x200 Doom), a **limited 248-colour palette** (6x6x6 cube + 32 greys),
  a light ordered dither, brightness in **bands** and **distance fog** that darkens the far end of the office
- **F9** switches the look on/off (to compare with the modern look), **F10** cycles the pixel size (200 / 144 / 360 rows)
- It is a post-process over the finished 3D image (`scripts/ui/retro_post.gd`); the HUD and menus stay crisp on top

Not done yet (needs art): real Doom palette-style colour ramps, 64x64 pixel-art textures, billboard sprites with 8 angles
for people and props, a Doom-style status bar and hand-drawn weapon sprites.

## What's new in v0.9.1 (this branch)

- Fixed: the giant red disc on your desk (the cactus pot had a wrong top radius).
- Fixed: people ran away backwards when their workstation was turned round (the turn used a local angle instead of a global one).
- **Grenades are much lighter:** blood stains on the building are batched in one `BloodLayer` (MultiMesh) instead of thousands of single
  meshes, bleeding jets share a stain budget, only some torn-off pieces bleed, and people are torn apart two per frame.

## What was new in v0.9

- **No weapons at the start:** you begin empty-handed; after the guard hands you the card you **hold the access card**. The weapons
  (pistol, shotgun, grenade) are only unlocked **after the ATTACK AND DETHRONE GOD finale** (when you wake up).
- **Test shortcut: K** in the spreadsheet skips the whole sheet and goes straight to the finale.
- **Panic:** people who are wounded (pistol hit, lost an arm) jump up and **run away from you**, screaming, steering round walls, furniture and
  other people, and leave a trail of blood. They keep running until they bleed out or get far away.
- **Even more blood:** much bigger sprays, thicker jets from stumps and torn-off pieces, more stains on walls/ceiling/props, larger and
  spreading blood pools under bodies, bigger mist clouds.

## What was new in v0.8

- **Mission:** start in the lobby and **talk to the security guard** (floating SECURITY tag) to get an **access card** (the lifts refuse
  you without it; kill the guard and you take it from the body). Take the lift up, **find your desk** (east wing, back row: a cactus and a
  pink sticky note), look at it and press **E to start working**.
- **Work = a game inside the game:** a spreadsheet opens; type the result of each calculation (+ - × ÷, order of operations) into column C and
  press Enter. Wrong answers buzz and clear the cell, Esc stands up (progress is kept). Ten correct cells and...
- **...the finale:** a psychedelic wave floods the screen - it blurs, shakes, ripples and drowns in colour - and a strange multi-coloured
  message appears: **ATTACK AND DETHRONE GOD**. (Enter wakes you up after a while.)
- **Conversations:** press E on any person to talk. A box at the bottom shows what they say (typed out) and your possible answers:
  Up/Down (or W/S) or 1-4 pick one, Enter/E/Space confirms, Esc walks away. The guard, the receptionist, programmers and ordinary workers all
  have their own conversation trees (`scripts/story/dialogues.gd`); the guard's depends on how the mission is going.
- **Gore, turned up:** every torn-off piece (grenade or shotgun) **keeps spurting blood** while it flies, jets of blood leave **stains on walls,
  ceiling, floor, furniture and other people**, a grenade sprays the whole neighbourhood, and people who were shot **carry the wounds** on their
  bodies (they stay on the corpse).
- Fixes: toilet bowls face the stall doors; the grenade is held properly in the right hand; **aiming (RMB) slows you to a walk**.

## What was new in v0.7

- **Gore:** a headshot kills instantly. The **shotgun tears off whatever it hits** (arm, leg, head, or cuts the body in half at the
  waist) with blood spurting from the stump; a shotgun headshot rips the head off in a **red mist** and a **blood fountain** from the neck.
  Missing arms keep bleeding.
- **Ammo:** pistol magazine 17 (reserve 85), shotgun tube 8 (reserve 32) — modelled on the real counterparts. **R** reloads
  (magazine swap animation; shotgun loads shell by shell). The HUD shows `loaded / reserve`.
- **Grenade (key 0):** left click throws it, 2.4 s fuse, it bounces. The blast tears people into pieces, wrecks props, glass and doors,
  shakes the camera; walls shield what is behind them.
- **The building:** you start in the **lobby** (reception, sofas, vending machine, a security guard) and must cross it to the **lifts**.
  Off the lobby: a **corridor** with doors to the **canteen** (counter, coffee machines, fridges, tables), the **toilets** (stalls, urinals,
  sinks, mirrors), a janitor's closet and a small office. The lifts take you up to the open-space floor (and back).
- **E interaction:** doors swing away from you (wooden ones can be shot to splinters, glass ones shatter), flush toilets, run taps
  (water floods the floor), vending machines drop cans, coffee machines pour; lift buttons call the cab and send it to the other floor.
  Smash a toilet or sink and the pipe floods the room.

## What's in v0.5

- ASCII-art intro → main menu (PLAY / QUIT) → Level 1 (open-space office, 48 workstations, glass meeting room, copier corner)
- **People:** ~50 office workers (women and men, random business-casual outfits) sit at their desks typing, sit around the
  meeting table, stand by the copiers / water cooler / whiteboard, chat in the aisles, and a few pace the corridors.
  Plus a group of **heavy-set programmers** in hoodies and baggy trousers or T-shirts with silly slogans
  ("IT WORKS ON MY MACHINE", "U MNIE DZIAŁA"...). They look at you when you get close.
- **Hitboxes:** every body part is shootable. Head hurts ×3, torso ×1, legs ×0.6, arms ×0.5. Enough damage and the
  person drops into a **ragdoll** that stays on the floor for good (KO counter in the HUD). Shoot the chair away and
  whoever sits on it falls too.
- No enemies that shoot back yet; walk, jump, shoot. **Weapons:** pistol (key 1), pump-action shotgun (key 2 / mouse wheel)
- **Glock-style pistol** and **Mossberg-style shotgun**, both detailed models held in two hands (the office worker wears a watch)
- **Accuracy:** from the hip, bullets land anywhere inside the **crosshair circle** (it widens when you run, jump or keep
  firing); hold the **right mouse button** to aim down the sights (slight zoom, steadier mouse): bullets go where you aim
- Monitors show **five different office applications** (word processor, spreadsheet, presentation, mail, video call)
- **Game rule: practically everything can be destroyed**, and the pieces stay on the floor forever:
  monitors, **PCs** (tough: the front panel flies off half-way and they start smoking), phones, **keyboards**, mice, mugs, papers,
  copiers, chairs, **fire extinguishers (burst into a powder cloud)**, **wall clocks**, **the screens between workstations**,
  bins, plants, water cooler, posters, whiteboard, **ceiling lights (the room gets darker)**
- **Glass** (meeting room walls and all windows): shots 1–2 leave spider-web cracks, then it shatters into shards
- **Desks are hard but have four legs:** shoot one off and the desk tips over (real physics); everything on it falls off
- **Sound:** footsteps while running, a grunt when jumping, a thud when landing (all synthesised placeholders).
  Put your own `jump.ogg` / `.wav` in `assets/audio/` to replace the jump sound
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
  weapons/weapon.gd        base class: hitscan, pellets, recoil
  weapons/pistol.gd  shotgun.gd  weapon_holder.gd (1/2 switching, aiming, zoom)  hands.gd (hands/sleeves)
  props/destructible.gd    every breakable thing (health, damage stages, effects, debris)
  props/desk.gd            desk with breakable legs, tips over
  props/glass_pane.gd      cracks, then shatters
  characters/              look.gd (random appearance), person_model.gd (body meshes + hitbox boxes),
                           person.gd (animation, damage, ragdoll), hitbox.gd
  props/debris.gd          permanent fragments
  level/level_01.gd        builds the open-space floor from boxes; ground_floor.gd = lobby, corridor, canteen, toilets (second floor at x = 130)
  world/                   interactable.gd (E protocol), door.gd, elevator.gd
  story/                   dialogues.gd (conversation trees), dialogue_ui.gd, spreadsheet_ui.gd (the work game), finale.gd (psychedelic ending)
  autoload/quest.gd        the mission state (card -> desk -> work -> finale)
  ui/                      intro, main menu, HUD, pause menu, ASCII logo, UI helpers
  util/                    explosion.gd (grenade blast), blood_jet.gd (blood stains from jets), Shapes (rounded boxes, mesh merging), Mats (procedural materials), Build, Fx, Sfx (synth sounds)
tests/retro.tscn           retro look: chunky, 248-colour palette, F9/F10
tests/smoke.tscn           automated gameplay smoke test (props, weapons); people.tscn = crowd, hitboxes, ragdoll, gore;
                           weapons.tscn = ammo/reload/aim speed; explosion.tscn = grenade; world.tscn = rooms, doors, lifts, E use;
                           gore.tscn = blood stains and wounds; story.tscn = conversations, mission, spreadsheet, finale
                           gallery.tscn / people_gallery.tscn = model close-ups
tools/export_windows.sh    builds dist/OfficeMeltdown-windows.zip
dist/                      prebuilt Windows build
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
godot --rendering-driver opengl3 --path . res://tests/smoke.tscn    # props + weapons (needs a display; xvfb on CI)
godot --rendering-driver opengl3 --path . res://tests/people.tscn   # crowd, hitboxes, ragdolls, gore
godot --rendering-driver opengl3 --path . res://tests/weapons.tscn  # magazines, reload
godot --rendering-driver opengl3 --path . res://tests/explosion.tscn # grenade
godot --rendering-driver opengl3 --path . res://tests/world.tscn    # building, doors, lifts, E interaction
godot --rendering-driver opengl3 --path . res://tests/retro.tscn    # retro look
godot --rendering-driver opengl3 --path . res://tests/gore.tscn     # blood, wounds, bleeding pieces, fleeing wounded
godot --rendering-driver opengl3 --path . res://tests/story.tscn    # mission, conversations, spreadsheet, finale
```

Walks, jumps, shoots a wall and a monitor, destroys props, opens the pause menu; exits non-zero on failure.
Set `SHOT_DIR=/some/dir` to also save screenshots.
