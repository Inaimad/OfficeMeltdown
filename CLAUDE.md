# Office Meltdown — working notes for Claude

Godot 4.4.1 project (GDScript, Compatibility renderer). Doom II style 3D shooter set in an open-space office.
Owner works on Windows and macOS. See README.md for layout and controls.

## Rules

- **This is the `claude/doom-look-prototype` branch**: an experiment with a Doom II-like look (see README). Keep it separate from
  the main line; `dist/OfficeMeltdown-windows.zip` on this branch is the *retro* build.

- **ALWAYS ship a fresh Windows build with every change.** The owner plays by downloading
  `dist/OfficeMeltdown-windows.zip` (contains `OfficeMeltdown.exe`, single file) — they do not build locally.
  After any gameplay/content change: run the smoke test, run `tools/export_windows.sh`, and commit the
  updated `dist/OfficeMeltdown-windows.zip` together with the code, then push.
- Run ALL tests (smoke, people, retro, weapons, explosion, world, gore, story) before exporting: `SHOT_DIR=<dir> godot --rendering-driver opengl3 --path . res://tests/smoke.tscn` , `.../people.tscn`, `.../retro.tscn`, `.../weapons.tscn`, `.../explosion.tscn`, `.../world.tscn`, `.../gore.tscn` and `.../story.tscn`
  (use `xvfb-run -a -s "-screen 0 1280x720x24"` on a headless Linux box). Each must print `RESULT: ALL PASSED`. (smoke.tscn sets `level.spawn_people = false` so people do not block the line of fire.)
  `tests/gallery.tscn` renders close-ups of every prop and both weapons (useful for visual checks).
- **Game rule: practically everything can be destroyed.** Any new decor/prop must be a `Destructible`
  (add a `Kind` + a parts function in `scripts/props/destructible.gd`), a `Desk`, or a `GlassPane` — not a
  static decoration. Only the room shell (floor, ceiling, walls, pillars) is indestructible for now.
  Destroyed things leave permanent debris; gas clouds (powder/smoke) are the only effects that fade.
- Don't put model identifiers in commits/PRs.

## Environment recipe (cloud/Linux)

- Godot: https://github.com/godotengine/godot/releases/download/4.4.1-stable/Godot_v4.4.1-stable_linux.x86_64.zip
- Export templates: the `Godot_v4.4.1-stable_export_templates.tpz` from the same release, unzipped, `templates/*`
  copied to `~/.local/share/godot/export_templates/4.4.1.stable/`.
- First run after a fresh checkout: `godot --headless --path . --import`.

## Gotchas learned the hard way

- `SurfaceTool.append_from` silently drops NON-indexed meshes when merged with indexed ones: every generated
  mesh (see `Shapes._build_rbox`) must call `st.index()`.
- GodotPhysics: **cylinder-vs-box contacts against the big floor give phantom contacts** that pin rigid bodies
  (a desk would not tip over). Use `BoxShape3D` for anything that moves (see Desk legs). Only static fat columns use cylinders.
- Props are frozen `RigidBody3D`s (act static) so they can be released when the desk under them collapses.
- Debris (`Debris`) is intentionally permanent: it sleeps where it lands. Do not add despawn timers.
- A `.tscn` root node type must match its script's `extends`.
- **Particles: set the emitter's position BEFORE `add_child`** (see `Fx._emitter`). Setting `global_position`
  afterwards made the first burst spawn at the world origin — sparks appeared mid-map instead of at the hit.
- Sounds are synthesised in `Sfx`. Quake's real sounds can't be shipped (id Software's copyright, and this is for Steam);
  drop your own file at `res://assets/audio/jump.ogg|wav|mp3` and `Sfx.jump()` uses it instead of the synthesised grunt.
- Weapons (`scripts/weapons/`): `Weapon` base class owns spread/bloom/aiming. For a new weapon set `rest_pos` (hip) and
  `ads_pos` = (0, -sight_height, -distance) so the sight line passes the screen centre. The crosshair radius is computed
  from the weapon's current spread cone (`Weapons.crosshair_radius`), so what you see is the accuracy. Viewmodels are
  built from `Shapes` parts + `Hands.limb/forearm`; shape-alikes only, no brand names or logos (Steam trademark safety).
- Smoke test fires with `_weapons.force_aim = true` (zero spread) so shots hit exactly; hip accuracy is tested separately.
- People (`scripts/characters/`): a `Person` is a skeleton of pivot nodes (hips, torso, head, arms, legs); every pivot carries one
  merged mesh and one `PersonHitbox` (StaticBody3D on layer 1) so bullets hit the animated body. Dying = `_ragdoll()`: each pivot
  becomes a RigidBody3D (layer 2) joined by PinJoint3Ds, frozen after 4 s (they would jitter forever otherwise) and never removed.
  Meshes use unit-size ellipsoids/cylinders scaled per person — do NOT use `Shapes.pbox` with per-person sizes (every unique
  size generates a new mesh in GDScript and makes the level load for seconds).
- Retro look = `RetroPost` (CanvasLayer -1, above the 3D view, below HUD): samples the screen on a coarse grid, quantises to a
  248-colour palette, bands the brightness. Canvas `hint_screen_texture` shaders read everything drawn before them, so the HUD
  (layers >= 1) stays crisp. Palette trap: per-channel quantisation with different level counts (6/7/6) tints greys green/purple -
  keep equal levels and a separate grey ramp. Real downscaling (SubViewport) would be faster but breaks mouse-look input scaling.
- Smoke-test tip: freed nodes can't be passed to typed (`Node`) parameters — keep helper params untyped.
- Building (`scripts/level/ground_floor.gd`): the ground floor is built at `Level01.GROUND_OFFSET` (x = 130) and you spawn there; lifts
  (`Elevator`) teleport you to their partner on the open-space floor. Anything you can use with E implements
  `interact_prompt() -> String` + `interact(player)` and must be on collision layer 1 (the Player's use-ray, REACH 2.4);
  `Interactable` is a ready-made button. A button must **stick out of the wall** (walls are 0.2 thick) or the ray hits the wall first.
  Keep a free lane in front of every door: a table in the doorway blocked the canteen door once. `tests/world.gd` walks through it all.
- Gore: `Person.hit(part, amount, pos, normal, dir, dismember)`; headshots always kill, `Weapon.dismembers` (shotgun) cuts the part off.
  `Explosion.detonate(level, origin)` processes people first (gib), then props; `blast(origin, power)` is the protocol for props.
- Interaction ray / lambdas: never capture a node that may be freed in a Callable — bind its instance id instead.
- Mission / conversations (`scripts/autoload/quest.gd`, `scripts/story/`): `Quest` (autoload) holds the state; the level calls `Quest.reset()` first and adds
  `DialogueUI`, `SpreadsheetUI`, `Finale` (found via groups "dialogue" / "spreadsheet" / "finale"). A `Person` talks if it has an `npc_id` (tree in
  `Dialogues.tree`); `PersonHitbox` forwards `interact_prompt/interact` to it. While a UI is open `Player.locked = true` (no walking, looking, shooting;
  the UI's `_input` swallows keys). The player's use-ray also sees **layer 3** (value 4): use-only volumes (e.g. the work spot over your desk) that
  bullets and grenades ignore. Anything that is set `locked` must unlock on every exit path.
- Test gotcha: `force_aim = true` also slows the player to walking pace (aim_speed_factor); tests that walk must turn it off first.
- Blood (`Fx.splat/splatter/spray_marks/wound`, `BloodJet`, `Mats.blood`): stains are quads parented to whatever they hit (so they move with props/people),
  max `Fx.MAX_SPLATS`, oldest recycled; `Fx.fountain` carries a `BloodJet` that traces drop arcs (so blood lands where it would). Wounds are stored on the
  `Person` (`_wounds`) and re-created on the ragdoll bodies in `_make_body`. Never pass a zero normal to `Basis.looking_at`.
- Weapons are locked until `Quest.armed` (set by the finale's `wake()` via `Quest.arm()`): `Weapons._apply()` decides what is in your hands (nothing, the
  `CardView` access card, or the selected weapon). Tests that shoot/switch weapons must set `level.armed_at_start = true` before `add_child(level)`
  (`Weapon.fire()` itself works without it). In the spreadsheet K skips straight to the finale (a testing shortcut the owner asked for - keep it).
- Wounded people flee (`Person._panic/_flee`, pose "run"); a test that shoots the same person several times must reset `fleeing`/`pose` between shots.
- `Shapes.pcyl(..., top_radius)` is an ABSOLUTE radius in metres (not a ratio): a cactus pot with 0.8 became a 1.6 m red disc on the desk.
- Never set `rotation.y` of a `Person` from a world-space heading: its parent (a workstation) may be turned round; use `global_rotation.y`.
- Blood performance: stains on static things (group "world", not doors) go into `BloodLayer` (MultiMesh, 4 draw calls); only stains on moving things
  are single nodes (`Fx.MAX_SPLATS`). Jets spend a shared per-second budget (`Fx._take_budget`). Tests count stains with `Fx.splat_total/static_splats`.
  Anything per-gib (jets, rays, bodies) multiplies by the number of people in the blast - keep it small; `Explosion` handles two people per frame.
