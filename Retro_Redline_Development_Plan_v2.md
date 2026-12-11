# RETRO REDLINE — Master Development Plan v2 + Full Implementation Source

**Date:** December 10, 2026  
**Status:** Source delivered; asset and Python gates verified; Godot runtime gates pending.  
**Target:** Native Godot 4.x 2D racing game, Windows first, controller-friendly; preserve original scope.  
**Use with:** `Retro_Redline_Implementation_Kit.zip` and the owner's original `Wheels_in_pixels(1).zip`.

## 0. IDE directive (authoritative)

Do not restart an existing project. Inspect the repository, installed Godot version and current implementation before integrating. The code in this package is actual source, not snippets or pseudocode. If a repository already implements an equivalent system, reconcile the contracts and preserve the working implementation rather than copying competing systems over it. Start from the real source files in the ZIP; Appendix A reproduces them in full for review. Do not execute code by scraping the Markdown if the actual files are available. Preserve the owner's approved full game scope in the retained specification. Do not mark any engine feature complete based solely on the delivered code.

### 0.1 Verified assets and material decisions

- **26 vehicles, 195 vehicle sheets, 3,120 directional cells, 224 total PNGs.** All 16-frame sheets were decoded and nonempty alpha verified. Actual sheet distributions: 173 at 736×54, 14 at 736×55, eight Formula Grand Prix sheets at 512×32. No blanket 46×54 rule. Default Compact Rally Hatch sheet begins horizontal; the default atlas orientation convention is proposed from visual inspection, with per-vehicle overrides. Human approve before release.
- Retain exact paths, including the pack's spelling `Enviroment/`, case, filenames, and untouched original art. No separate license file, audio, UI or fonts found. Do not redistribute the art without confirmed permission; the source archive excludes PNGs and reconstructs local data from the supplied ZIP.
- The road/terrain sheets are 192×64 and use a 16px cell grid. The measured 47-variant road mask table is embedded in the importer and used by both authoring and runtime. `custom_race_track_tileset.png` is 640×640 and is not the same blob atlas. Its separate geometry, and the official nitro/smoke animation timing, still need visual mapping.
- Use 5 pixels/metre as the **provisional** physical scale. Physics is SI internally: speed m/s, distance m, force N; only movement and track geometry convert to px. Quarter-mile drag is 402.336m. Vehicle sizes, pivots and anchors are inferred from alpha bounds; confirm visually and adjust through Asset Studio. The importer records original SHA-256 and never overwrites a changed original PNG.
- Start in Compatibility, nearest-neighbor pixel art, 1280×720 logical viewport, 60Hz physics, 2× single-player camera zoom; compare alternatives on real hardware. This is a dev baseline, not a finalized aesthetic or a rejection of HDR lighting later.

### 0.2 Revised implementation sequence and mandatory early proofs

| Gate | Development change | Stop / acceptance condition |
|---|---|---|
| RR-00 | Actual asset import, exact engine pin, tests, early Windows export | Import clean; Python test report; export launch on target machine; do not continue on parser errors |
| RR-01 | SI two-axle dynamics, separate bike tuning, live lab, asset review, telemetry, automatic benchmarks | All 26 models render/orient correctly; starter, drift, supercar, bike and heavy vehicle feel distinctly different; validate brake, reverse, tire force, wet/loose surfaces, stop distance and yaw |
| RR-02 | 47-variant route authoring, Track Studio, terrain painting, barrier brush, auto-grid, directional gates, custom registry | Run Python validation and test generated tracks in engine; validate no blocked grid, shortcuts, unsafe barriers or wrong-facing gates |
| RR-03 | Playable polished vertical slice; early shared-world split-screen, device routing, replay hooks and visual standards | Complete actual eight-driver race and retry; prove two viewports render one world and keyboard+pad cannot cross-control; inspect pixel clarity and frame time |
| RR-04 | AI personalities, route anticipation, traffic, draft, impacts, tire/damage/pits; run AI matrix | 12 AI-only scenarios, at least 6/8 finishers each as first minimum; investigate every DNF or excessive reset; no hidden physics advantages |
| RR-05 | Race modes and records, ghost/replay, additional tracks | Each mode finishes or fails cleanly; check timing, direction, invalid laps and ghost compatibility |
| RR-06 | Career/economy, dealer and used stock, mastery, rival/spec/family/endurance events, tuning presets, comparison, custom championships | Starter eligibility, measured rating calibration, progression solvency, transactional saves; no reward duplication, replay or sandbox leaks |
| RR-07 | Complete local play, full menu navigation, controller remapping and production replay | Hardware tests, controller focus, independent HUD/results, camera and input isolation |
| RR-08 | Production presentation and optimization, audio, weather, light and HDR profiles | Measured GPU/CPU/frame-time and actual screenshots; visual quality gate on laptop and desktop |
| RR-09 | Final in-game editor using same track data and authoring contracts | Full player editor save/load/test-drive/reverse and all original editing tools; no divergent track format |
| RR-10 | Integrate, balance, QA and release | All original approved requirements accepted or explicitly deferred by owner; Windows export |

**Gating rule:** Do not spend time polishing final garage screens, expanding career content or mass-producing courses until the vehicle laboratory and first circuit feel right. Do not spend weeks building a generalized editor framework before a real asset-backed playable slice. Use new tooling to speed creation, not as a substitute for playable milestones.

### 0.3 Code-backed improvements in this delivery

| Improvement | Actual files (complete source in Appendix A) | Verification / boundary |
|---|---|---|
| Automated asset pipeline | `tools/import_assets.py`, `tools/asset_studio.py`, `scripts/catalog.gd`, generated manifest | Import and hash tests passed; graphical review tool not executed; axle and collision values need approval |
| Improved vehicle physics | `scripts/vehicle_model.gd`, `scripts/vehicle.gd`, `scripts/input_router.gd` | Two axle slip/forces, front/rear load transfer, friction circle, FWD/RWD/AWD, torque, gears, collision impulse, simplified bike lean proxy, traction aids and tire/boost wear. Full mechanical differential/lean simulation and physical tuning remain future refinements |
| Vehicle laboratory and balancing | `tools/build_lab.py`, `scripts/benchmarks.gd`, `scripts/main.gd` | Seven stations, live tune, save/load, grip/load display, actual-model measurement functions; Godot measurements not run. Authored PR values are starting data; measured PR candidate is not yet authoritative |
| Track authoring and validation | `tools/track_author.py`, `tools/track_studio.py`, `tools/build_tracks.py`, `tools/build_registry.py`, `scripts/track.gd` | Real 16px atlas, route brush, editable geometry, connected masks, paint/barrier brush, tire scatter, reference overlay, grid and gates, reverse and registry. Geometry tests passed; GUI/runtime/clearance and final editor pending |
| AI improvements | `scripts/ai_driver.gd`, `scripts/race_session.gd`, `tests/run_ai.gd` | Seven profiles, target speed, lookahead, overtaking/recovery and batch test. Fine defense/tire strategy, safe overtakes and finish rates require tuning |
| Race and replay | `scripts/race_session.gd`, `scripts/replay.gd`, `scripts/main.gd` | Circuit, time trial, drift, drag, elimination, rally rule branches, ordered gates, results, bounded visual samples and compatible ghost; mode edge cases and ghost validity must be tested |
| Career expansions | `scripts/career.gd`, `scripts/economy.gd`, `scripts/main.gd`, `scripts/save_store.gd` | Dealer brands/new and used, ownership, prices, mastery/history, parts/tunes/presets, rival/spec/family/endurance events, class eligibility, custom circuit championship and records. Development panel, not final UI; persistent schema validation and economy/AI balancing remain |
| Early multiplayer | `scripts/input_router.gd`, `scripts/main.gd`, `scripts/race_session.gd` | Shared World2D, distinct cameras/HUD, keyboard and one pad prototype. Actual pad hardware, full device joining/remapping, two-pad UI and rumble remain original acceptance work |
| Visual/performance tools | `scripts/race_fx.gd`, `shaders/*.gdshader`, `scripts/main.gd`, `scripts/track.gd` | Nearest filtering, restrained wetness, night tint, camera smoothing, bounded skid/dust, debug gates/AI targets/forces, p95 frame timing, draw calls, memory. Final HDR, lighting masks, SFX/music and effects animation not implemented in this kit |
| Tests/packaging | `tests/test_tools.py`, `tests/run_all.gd`, `tests/run_ai.gd`, `tools/setup.ps1`, `.github/workflows/validate.yml`, `export_presets.cfg` | 11 Python tests passed with pack; Godot unit/AI/import/export and hardware acceptance pending |

### 0.4 Integration commands and test evidence



1. Unzip into a separate working folder (or merge carefully into the existing repository after reviewing its current implementation). Do not overwrite an existing game automatically.
2. Use Python 3.10+ with Tkinter and Godot 4.4+ (prefer the exact installed Godot 4.7.x build if it passes the tests). Use the **console** executable on Windows for logs. The typed `for` loop syntax requires a modern 4.x build; do not use 4.3 with this kit without adapting it.
3. In PowerShell at this folder, with your actual paths:

```powershell
$AssetZip = 'C:\YourAssets\Wheels_in_pixels(1).zip'
$Godot = 'C:\Godot\Godot_v4.7.2-stable_win64_console.exe' # use the executable you actually have
.\tools\setup.ps1 -AssetZip $AssetZip -Godot $Godot
& $Godot --path .
```

If PowerShell policy prevents running the script, run the individual commands below rather than changing system-wide execution policy:

```powershell
python -m pip install -r requirements.txt
python tools/import_assets.py $AssetZip
python tools/build_tracks.py
python tools/build_lab.py
python tools/build_registry.py
$env:RR_ASSET_ZIP = $AssetZip
python -m unittest discover -s tests -p test_tools.py -v
& $Godot --version
& $Godot --headless --path . --editor --import
& $Godot --headless --path . --script res://tests/run_all.gd
& $Godot --path .
```

Open `project.godot` in the editor. The lab is the default scene. W/S or arrows throttle/brake, A/D or arrows steer, Space handbrake, Shift boost, R reset, Q/E manual shifts. Gamepad P2: left stick steer, RT/LT throttle/brake, A handbrake, B boost, Y reset, shoulders shift. Select keyboard+pad in the left panel and restart the session. Do not use two local devices on an unverified race until the split-screen gate passes.

## Authoring tools

```powershell
python tools/asset_studio.py    # review cardinal sprites, collision footprints, axle/exhaust/light markers
python tools/track_studio.py    # route editing, real atlas preview, reference overlay, paint/barrier brush, undo, reverse
python tools/build_registry.py # register newly exported course data
```

After saving asset overrides, rerun `tools/import_assets.py`. After authoring a track, regenerate the registry and restart the Godot app. The authoring UI is a developer tool, not the final integrated player-facing editor.

## Testing and export

```powershell
& $Godot --headless --path . --script res://tests/run_all.gd
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_ai.gd
# Install matching Godot export templates before this command.
New-Item -ItemType Directory -Force build | Out-Null
& $Godot --headless --path . --export-release 'Windows Desktop' build/RetroRedline.exe
```

Read the entire import/test log, not just the exit code. The AI runner produces `user://qa/ai_matrix.json`; the unit runner writes `user://qa/vehicle_benchmarks.json`. Runtime artifacts, profiles, ghost records and lab tunes are local user data. These Godot commands have not been run in the authoring environment because no Godot executable was available. Do not declare the kit runnable until these gates pass. Python tests were actually run with the supplied asset ZIP (11 passed); see `docs/VERIFICATION.md`.


### 0.5 Actual asset audit



**ZIP SHA-256:** `5d7fc035f7ab28069d68bda2e20ba3911b2afa1fd9268a71eb0eb4f311a8ebfb`

Source paths retain exact spelling, including `Enviroment/`. The ZIP has 259 entries including directories, 224 PNGs, 195 vehicle sheets, 26 models (22 cars and four bikes), 20 tilesets, seven environment PNGs and two VFX PNGs. There is one grid README; no separate license, audio, fonts, or UI art appears in the ZIP.

## Vehicle roster and source frames

| Model | Family | Liveries | Frame dimensions | Frame 0 heading (proposed) |
|---|---|---:|---|---:|
| `Bologna_Superbike` | bike | 7 | 46 × 54 | 90° |
| `Classic_Bug` | muscle | 8 | 46 × 54 | 90° |
| `Classic_Italian_Scooter` | bike | 7 | 46 × 55 | 90° |
| `Classic_Mako_Vette` | muscle | 8 | 46 × 54 | 90° |
| `Compact_Rally_Hatch` | rally | 6 | 46 × 54 | 0° |
| `Dirt_Mud_Bike` | bike | 7 | 46 × 55 | 90° |
| `Formula_Grand_Prix` | super | 8 | 32 × 32 | 90° |
| `Grand_Royalty_Limo` | novelty | 8 | 46 × 54 | 90° |
| `Group_B_Legend` | rally | 8 | 46 × 54 | 90° |
| `Hachiroku_Drifter` | rally | 8 | 46 × 54 | 90° |
| `Heavy_Tactical_SUV` | offroad | 8 | 46 × 54 | 90° |
| `High_Wing_Muscle` | muscle | 8 | 46 × 54 | 90° |
| `Hyper_Electric_Future` | super | 1 | 46 × 54 | 90° |
| `Iron_Chopper` | bike | 7 | 46 × 54 | 90° |
| `Italian_Supercar_87` | super | 8 | 46 × 54 | 90° |
| `Midnight_Godzilla` | rally | 8 | 46 × 54 | 90° |
| `Military_Luxury_4x4` | offroad | 8 | 46 × 54 | 90° |
| `Modern_Monster_Pickup` | offroad | 8 | 46 × 54 | 90° |
| `Open_Wheel_Roadster` | super | 8 | 46 × 54 | 90° |
| `Polygon_Truck` | offroad | 8 | 46 × 54 | 90° |
| `Pony_Fastback_70s` | muscle | 8 | 46 × 54 | 90° |
| `Retro_Wedge_70s` | super | 8 | 46 × 54 | 90° |
| `Stuttgart_91` | super | 8 | 46 × 54 | 90° |
| `Tiny_British_Hot_Hatch` | rally | 8 | 46 × 54 | 90° |
| `TukTuk_Utility_3W` | novelty | 8 | 46 × 54 | 90° |
| `Vintage_Fins_Limousine` | novelty | 8 | 46 × 54 | 90° |

All sheets have 16 horizontal frames. 173 sheets are 46×54 per frame; 14 (Dirt Mud Bike and Classic Italian Scooter) are 46×55; eight Formula Grand Prix sheets are 32×32. Default orientation visually inferred from contact sheet (not an official per-model orientation map): frame index decreases angle by 22.5°, most frame 0 faces down (+90° in screen coordinates), Compact Rally Hatch faces right (0°). Review all liveries/markers in the asset tool before signing off.

## Environment / tiles / effects

| Path | Actual dimensions |
|---|---|
| `Enviroment/Grid Slots.png` | 736 × 55 |
| `Enviroment/barrier_black.png` | 144 × 16 |
| `Enviroment/barrier_green.png` | 144 × 16 |
| `Enviroment/barrier_red.png` | 144 × 16 |
| `Enviroment/barrier_white.png` | 144 × 16 |
| `Enviroment/barrier_yellow.png` | 144 × 16 |
| `Enviroment/tire.png` | 16 × 16 |
| `Tilesets/custom_race_track_tileset.png` | 640 × 640 |
| `Tilesets/dirt_1.png` | 192 × 64 |
| `Tilesets/dirt_2.png` | 192 × 64 |
| `Tilesets/grass.png` | 192 × 64 |
| `Tilesets/grass2.png` | 192 × 64 |
| `Tilesets/grass2_dirt2_mix.png` | 192 × 64 |
| `Tilesets/grass2_dirt_mix.png` | 192 × 64 |
| `Tilesets/grass2_sand_mix.png` | 192 × 64 |
| `Tilesets/grass3.png` | 192 × 64 |
| `Tilesets/grass3_dirt2_mix.png` | 192 × 64 |
| `Tilesets/grass3_dirt_mix.png` | 192 × 64 |
| `Tilesets/grass3_sand_mix.png` | 192 × 64 |
| `Tilesets/grass_dirt2_mix.png` | 192 × 64 |
| `Tilesets/grass_dirt_mix.png` | 192 × 64 |
| `Tilesets/grass_sand.png` | 192 × 64 |
| `Tilesets/race_track_1.png` | 192 × 64 |
| `Tilesets/race_track_2.png` | 192 × 64 |
| `Tilesets/race_track_3.png` | 192 × 64 |
| `Tilesets/sand.png` | 192 × 64 |
| `Tilesets/sand_clean.png` | 192 × 64 |
| `VFX/Nitro/nitroVFX-Sheet.png` | 448 × 512 |
| `VFX/Smoke/Smoke-Sheet.png` | 192 × 320 |

The 192×64 atlases have 16px cells (12×4). A measured 47-entry blob-neighbor mapping from race_track_1 is included, excluding empty tile (10,1). Tests check nonempty mapped cells on the ten single-material atlases. The 640×640 custom track sheet is a separate authored sheet; do not blindly treat it as the same 47-cell atlas. The 448×512 nitro and 192×320 smoke sheets exist but their official animation sequence and frame anchors are not documented; no guessed animation is shipped. The barrier strip has 9 horizontal 16×16 cells; use eight orientations modulo 180° pending visual approval.

## Generated courses

| ID | Length (m; at proposed 5px/m) | Modes |
|---|---:|---|
| `copper_rally` | 638.474 | circuit, time_trial, drift, elimination |
| `copper_rally_reverse` | 638.474 | circuit, time_trial, drift, elimination |
| `desert_dunes` | 643.673 | circuit, time_trial, drift, elimination |
| `desert_dunes_reverse` | 643.673 | circuit, time_trial, drift, elimination |
| `quarter_mile` | 402.336 | drag |
| `redline_gp` | 656.072 | circuit, time_trial, drift, elimination |
| `redline_gp_reverse` | 656.072 | circuit, time_trial, drift, elimination |
| `ridge_stage` | 298.046 | rally |
| `vehicle_lab` | 1073.304 | circuit |

The measured asset dimensions are factual. Collision padding, car mass and engine/grip values, track layouts, prices, licenses, class ratings and physics scale are proposed game design data, not verified real vehicle specifications.

### 0.6 Verification and acceptance matrix



## Executed

- Opened the original ZIP, checked CRC, enumerated all paths and inspected the supplied grid README.
- Decoded 224 PNG textures; identified 26 vehicles / 195 liveries / 3,120 nonempty directional cells.
- Inspected default vehicle contact sheets and the road atlas at 16px cell scale; the asset review tool allows correction of proposed front-facing conventions and collision geometry.
- Extracted the original PNGs locally and compared SHA-256 of every extracted image against the source.
- Generated five stock track files, three reverse variants, one lab file, and a deterministic registry.
- Compiled Python source (`python -m compileall -q tools tests`).
- Executed all 11 Python unittest cases with the provided ZIP. Test log below.

## Not executed

Godot is not installed in the current environment and network DNS resolution failed when attempting to locate a download. Therefore GDScript parsing, physics integration, camera rendering, actual driving feel, audio, shader compilation, two physical controller tests, Tkinter GUI interaction, AI finish percentages, class balance, benchmark results and Windows export are **not verified**. The bundled Godot test runners are real test code; they may expose implementation defects that the IDE must fix. Do not mark these checks passed until locally executed. No license file appeared in the ZIP, so the archive contains metadata and source, not the original PNG art.

## Actual Python test log

```text
test_asset_catalog (test_tools.AssetTests.test_asset_catalog) ... ok
test_safe_zip (test_tools.AssetTests.test_safe_zip) ... ok
test_all_47_masks (test_tools.TrackTests.test_all_47_masks) ... ok
test_bad_spec (test_tools.TrackTests.test_bad_spec) ... ok
test_drag_distance (test_tools.TrackTests.test_drag_distance) ... ok
test_generated_files (test_tools.TrackTests.test_generated_files) ... ok
test_geometry_reference (test_tools.TrackTests.test_geometry_reference) ... ok
test_intersections (test_tools.TrackTests.test_intersections) ... ok
test_invalid_grid (test_tools.TrackTests.test_invalid_grid) ... ok
test_invalid_mask (test_tools.TrackTests.test_invalid_mask) ... ok
test_stock_geometry (test_tools.TrackTests.test_stock_geometry) ... ok

----------------------------------------------------------------------
Ran 11 tests in 1.228s

OK

```



| Gate | Required evidence | Status in this delivery |
|---|---|---|
| RR-00 asset import | 26 models, 195 sheets, 224 PNGs, correct dimensions, hashes, 3,120 nonempty frames | Python PASS |
| RR-00 Python test suite | 11 passing tests with authorized ZIP | PASS |
| RR-00 Godot import | pinned executable version, parse/shader/resource logs without errors | NOT RUN |
| RR-00 Windows packaging | matching templates, actual exported EXE launch | NOT RUN |
| RR-01 vehicle laboratory | all models drive; compare mass, torque, drive distribution, slip, reverse and brake; check measured times/rating | NOT RUN |
| RR-01 asset visual approval | 26 default vehicles and livery orientations, pivot, collision bounds, axle and marker review | default contact sheets inspected; approval pending |
| RR-02 geometry | 47 masks, nine data files, valid grid, gates, connected route and 402.336m drag | Python PASS |
| RR-02 studio | actual atlas previews, reference overlay, brush, undo/redo, export and load custom | GUI NOT RUN |
| RR-03 race | 8 racers, GO timing, ordered gates, correct results, reset and pause, no duplicate simulation | NOT RUN |
| RR-03 early split-screen | keyboard+pad, two camera/HUD views in one World2D, disconnect isolation | NOT RUN |
| RR-04 AI matrix | 12 scenarios × 8 racers, at least 6 finishers each; investigate all resets and impacts | NOT RUN |
| RR-04 service/physics | wet grip, collision impulses, draft line of sight, pit standstill replenishment | NOT RUN |
| RR-05 rules | circuit, time trial, drift, drag, rally, elimination; reject invalid mode/course | NOT RUN |
| RR-05 replay/records | pause, seek, angle wrap, no scoring during replay, valid matching ghost | NOT RUN |
| RR-06 economy | three D starters eligible, part purchase idempotent, save recovery, credit/no payout exploit, used vehicle/condition | NOT RUN |
| RR-06 career expansion | dealer, mastery/history, rival/spec cups, family event, endurance, presets, custom championship, license thresholds | NOT RUN |
| RR-07 local controls | device separation, remaps, pad menus, vibration, two controllers | early prototype; remaining original requirements open |
| RR-08 presentation | camera interpolation, target pixel scale, real art screenshots, light/audio/VFX quality and 60 FPS measured | NOT RUN |
| RR-09 final player editor | original in-game editor requirements; internal tools serve as implementation basis | OPEN |
| RR-10 release | all retained features approved, balancing, full QA, no missing licensed assets, Windows build | OPEN |

Each local gate must record exact command, executable version, Git commit, actual output, failures and owner approval. The AI threshold is a proposed quality floor, not a measured result. Do not disable or weaken tests just to pass CI.

### 0.7 Open work and explicit assumptions



- **RR-00 PARTIAL:** pack audited and deterministic Python importer/registry built; 11 Python checks passed. Godot import/export not run.
- **RR-01 PARTIAL:** complete new SI two-axle model source, lab, live tuning, benchmark and asset review sources supplied; no engine/runtime/visual sign-off.
- **RR-02 PARTIAL:** authored track generator, 47-mask atlas, nine generated definitions, authoring UI and asset-based road data; automated geometry checks pass. GUI and engine collision/track load require validation.
- **RR-03–RR-07 PARTIAL:** integrated development shell with race modes, AI, physics, local view/input setup, replay/ghost, basic career and expansions. Code provided, not runtime-tested, not equivalent to final game screens. See the test matrix.
- **RR-08 PARTIAL:** nearest-neighbor rendering, baseline wet materials, night tint, camera smoothing and bounded skid/dust effects. Actual audio, lighting, HDR profiles and final polish remain in original plan.
- **RR-09 OPEN:** internal Track Studio provides authoring implementation; player-facing Godot track editor and full runtime persistence still require original milestone work.
- **RR-10 OPEN:** game balance, QA, release export and original full feature acceptance remain.

Blockers: unavailable Godot binary here; supplied ZIP lacks separate license/audio/UI assets; exact GDD and Gemini transcript not attached this turn. No repository was supplied for merging. Do not overwrite existing working code when integrating. No unchecked feature is declared DONE.

The actual code files are the source of truth for implementation details. The following retained master plan defines the rest of the approved scope; where its original assumptions differ from Sections 0.1–0.7, the v2 decisions take priority. Pseudocode and original line references are historical, not drop-in source. Do not remove retained requirements just because they are not fully implemented by this delivery.

---

# Retained master specification — original scope, corrected by v2 decisions

**Status:** Retained requirements; the v2 implementation and gate matrix below govern execution.  
**Engine:** Godot 4.4+ for the supplied implementation (typed loops); pin the installed 4.7.x version if it passes the local gates.  
**Language:** Typed GDScript, Godot `.tscn` scenes and `.tres` resources, Godot canvas shaders.  
**Source:** `reference/original_transcript.md` (Gemini conversation, 3,465 logical lines including final fence). References `Lx–Ly` in these documents identify source line numbers, not new code.  
**Scope boundary:** This retained specification describes the full desired game. The v2 archive contains actual source and inspected asset metadata, but Godot execution has not been verified. Original transcript extracts are not included in this delivery; retrieve the prior reference package if needed.

## 1. Product vision and approved scope

Build Retro Redline as a native top-down 2D pixel-art racing sim with responsive, differentiated handling and a long-term garage/career loop. Use the Wheels in Pixels assets as the visual foundation. Make menus, driving, content creation, and local multiplayer part of one coherent game. Prioritize enjoyable, readable sim-inspired driving over an unsupported claim of full physical vehicle simulation.

| Area | Required scope retained from conversation |
|---|---|
| Vehicles | All 26 listed cars/bikes, verified liveries, six handling families, 16-direction art where verified, residual sprite rotation option, different mass/dimensions/traction, garage picker |
| Driving | Surface-dependent grip, drag, speed, drift/handbrake, reverse, boost, collisions, tire wear, pits, drafting, optional damage, ABS/TCS/steering assist, relative and absolute-stick steering, auto/manual gears, launch control |
| Competition | Circuit, time trial and ghost, drift, drag, elimination, rally point-to-point; quick race, championship, career, sandbox, test drive; ordered directional checkpoints, countdown, timing, standings, results, local records |
| AI | Racing line, overtaking/lane offsets, vehicle selection/liveries, difficulty, recovery and persistent rivals |
| Player feedback | Minimap, telemetry (speed/gear/nitro/tires/draft), racing-line aid, wrong-way/reset, skid marks, smoke, nitro, sparks, rumble, engine and tire SFX, dynamic cameras, music |
| Progression | Starter selection, owned garage, vehicle purchase/acquisition, credits, parts, tuning, D/C/B/A/S performance classes, licenses, achievements, event browser, championship points, statistics and persistent save |
| World | Asphalt, dirt, sand, grass; barriers, tire stacks, oil, puddles and pit lanes; clear/rain/random weather, day/sunset/night; stock tracks plus custom and reverse variants |
| Visuals | Pixel clarity, paint/hue and metallic sheen, wet-track effects, night lighting/shadows/underglow, mood grading, HDR 2D glow where supported, optional CRT/screen FX, heat haze, cloud/fog overlay |
| Local play | Two local players, shared race simulation, independent cameras/HUD/input and results, controller-friendly navigation |
| Creation | In-game Track Editor, tile/prop palettes, brush/erase/fill, reference overlay, path/checkpoint placement, metadata, grid preview, undo/redo, load/save, reverse, validation, test drive, custom track selection |
| Playback | Ghost recording/playback and full race replay with camera target and playback controls |

**Not approved by this source:** online multiplayer, real-money economy, real-car licensing, photorealism, 3D engine migration, cloud leaderboards. These are not part of the current deliverable. Vehicle acquisition and a complete test-drive return flow are implementation additions needed to make the source's progression/collection feature usable. All additions below are scoped to completing or hardening the approved game.

## 2. Source authority and engineering rules

- Later Godot 4 / Track Editor override (L1348–1359) supersedes earlier conflicting engine/rotation fragments. The referenced `Retro_Redline_GDD_and_Development_Roadmap.md` itself is **not supplied**. If found locally, compare against this plan and record discrepancies before extending scope.
- Original code (54 GDScript blocks, 5 shader blocks and 2 scene/folder sketches) is preserved as `.txt` under `reference/snippets`. There are patches, missing dependencies and unimplemented promises. Follow the audit, not the transcript's chronological paste order.
- Inspect the existing repository first. Do not discard working features or reinitialize a project. Record pre-existing issues; preserve assets and local changes. Keep project files modular (aim for 300–500 lines or less per script); separate UI, gameplay, IO and visuals. Split the 389-line track-editor fragment by responsibility as it grows.
- No invented asset paths, no unauthorized final placeholders, no dependencies requiring payment. Tests may use isolated synthetic shapes/data (not shipping art). Missing assets must produce a clear disabled/blocked state rather than a fabricated finished feature.
- Use typed interfaces for gameplay nodes; avoid loosely typed `Node`/`CharacterBody2D` references to unknown members. Centralize configuration and enums; no conflicting `GameState` metadata conventions. Initialize dependencies explicitly after loading track data. Use signals and immutable result snapshots instead of UI reaching into controller internals.
- Work in dependency order, keep a runnable main scene or clearly documented test harness, and maintain `docs/IMPLEMENTATION_STATUS.md` with milestone IDs, code touched, build/test commands, actual outputs, blockers and next work. Checkpoint in Git after a passing coherent milestone; no destructive branch changes. Do not declare visual or hardware tests complete based on headless tests.
- Build assets from their actual license and contents; do not publicly redistribute the pack unless permitted. Use original/authorized music and SFX. No internet services are required to run the game.

## 3. Inputs, asset pipeline and roster

### 3.1 Mandatory preflight

Use the verified audit in `docs/ASSET_AUDIT.md` and run `tools/import_assets.py` against the supplied ZIP. Review per-model visual orientation and collision marker overrides before final approval. Use a local asset scan tool or Godot EditorScript to write deterministic asset reports with hashes, dimensions, IDs, paths, orientation, frame rectangles, default livery, collision bounds and marker positions. Human-review sprite contact sheet; no blind slicing. Check case sensitivity on exported builds. The importer preserves the exact `res://assets/Wheels_in_pixels/` spelling. Do not modify original PNG files.

- The supplied pack confirms 22 cars + 4 bikes and 195 sheets; Hyper Electric Future has only its default livery. Use the generated catalog rather than inventing variants. Use stable vehicle IDs and livery IDs, map to actual imported `Texture2D` resources, build catalog `.tres`/manifest during import (not raw PNG scanning in exported PCK).
- Verify 16-direction layouts per livery (horizontal 16×1 verified in this pack; individual frame heights differ). Allow per-sheet grid, frame count, direction order clockwise/counterclockwise, zero-angle offset, source frame rectangles, and display offset. Generate one-frame garage thumbnails from the same atlas map. Never assume sheet width / 16 without checking. Use atlas filtering/region clipping to avoid neighbor bleeding.
- Inspect `Tilesets/` and listed `race_track_1–3`, `custom_race_track_tileset`, `dirt_1`, `dirt_2`, `sand`, `sand_clean`, `grass`, `grass2`, `grass3`, `Grid Slots.png`, `barrier_*.png`, `tire.png`, `nitroVFX-Sheet.png`, `Smoke-Sheet.png`. Preserve exact actual names. Derive tile size from README and atlas; add alternative tile/terrain mapping and custom surface metadata. Separate visual decoration from driveable surface layer.
- Validate texture dimensions, required atlases, collisions, marker alignment and every manifest resource in headless import and exported build. Asset ingestion must report missing/unknown IDs instead of assigning a generic rally preset silently. Derive bike/electric/compatibility tags once in catalog.

### 3.2 Roster and initial handling reference

| Family | IDs from Gemini transcript |
|---|---|
| Open-wheel & super | Formula_Grand_Prix; Italian_Supercar_87; Stuttgart_91; Hyper_Electric_Future; Retro_Wedge_70s; Open_Wheel_Roadster |
| Rally & drift | Group_B_Legend; Hachiroku_Drifter; Compact_Rally_Hatch; Tiny_British_Hot_Hatch; Midnight_Godzilla |
| Muscle & classic | High_Wing_Muscle; Pony_Fastback_70s; Classic_Mako_Vette; Classic_Bug |
| Off-road & heavy | Modern_Monster_Pickup; Heavy_Tactical_SUV; Military_Luxury_4x4; Polygon_Truck |
| Bikes | Bologna_Superbike; Dirt_Mud_Bike; Iron_Chopper; Classic_Italian_Scooter |
| Novelty / spec | Grand_Royalty_Limo; Vintage_Fins_Limousine; TukTuk_Utility_3W |

Starting class presets from L1294–1324 (reference raw px/s values; tune and migrate to a common scale in RR-01):

| Family | Accel px/s² | Max px/s | Steering rad/s | Legacy grip/retain | Offroad retention |
|---|---:|---:|---:|---:|---:|
| Super | 920 | 620 | 3.6 | 0.95 | 0.45 |
| Rally | 780 | 530 | 3.4 | 0.90 | 0.92 |
| Muscle | 860 | 560 | 2.9 | 0.86 | 0.65 |
| Off-road | 720 | 470 | 2.6 | 0.88 | 1.00 |
| Bike | 840 | 570 | 4.1 | 0.93 | 0.70 |
| Novelty | 600 | 430 | 2.4 | 0.85 | 0.60 |

Do not equate handling families with D–S performance classes. Define distinct per-model mass, wheelbase, collision footprint, drive type, acceleration/braking, top speed, grip rates and tire/boost behavior within each family. Give the three source starter cars (Classic_Bug, Compact_Rally_Hatch, Tiny_British_Hot_Hatch) unique D-class base ratings; use catalog overrides and track tests rather than identical family stats. Provide livery selection for both player and AI from manifest. Do not expose unavailable or invalid models until the asset issue is fixed.

### 3.3 Asset list for owner

| Priority | Needed input | Reason / action if missing |
|---|---|---|
| P0 | Wheels in Pixels ZIP supplied and inspected; separate license missing | Import locally from the original ZIP. Confirm distribution license before publishing. |
| P0 | Local Godot 4.4+ editor binary and matching Windows export templates (if exporting) | Pin version, import and test. No Godot binary is available in this authoring environment; run on owner machine. |
| P1 | Original GDD/roadmap referenced in transcript, if available | Reconcile any omitted answers and requirements; current plan is based on transcript only. |
| P1 | Engine loops (combustion/electric/bike as appropriate), skid/surface/impact/pit, UI/countdown/lap, boost and hazard audio | Proper sound layer. Use licensed assets or owner-created sounds; report missing clips, not fake filenames. |
| P1 | Menu/race music playlists with title/artist and permissions | Integrated music player; user can provide own beats. |
| P1 | Track references or approved original layouts; font/UI/icon art if not in pack | Named event tracks are not provided; build original tracks from real tiles and approved references. |
| P2 | Light masks, shadows, paint masks, rain particles and extra atmospheric art if needed | Simple procedural masks/particles/shaders are permissible production assets if implemented for intended style; verify appearance and license. |
| P2 | Two controllers for manual input testing | Keyboard + controller and two-controller split-screen test. |

## 4. Target architecture

Use a single race world and data-driven race configuration. Keep stable public contracts independent of internal scene paths. Path names are proposed structure; preserve existing equivalents if an existing project already has them.

```text
project.godot
assets/                        # licensed images/audio; imported resources
 data/                         # catalog .tres and stable IDs
  vehicles/ parts/ surfaces/ tracks/ events/ rivals/ licenses/
 scenes/
  app/                         # main menu, settings, track select, player setup
  garage/                      # starter/garage/dealer/parts/tuning
  race/                        # race_session, race_world, vehicle, checkpoints, hazards, props
  hud/                         # HUD, minimap, results, pause, replay UI
  editor/                      # integrated track editor and palettes
 scripts/
  app/                         # GameState, scene router, session configuration
  input/                       # input router, input providers, rumble
  vehicles/                    # VehicleController, stats, handling, transmission, damage, assists
  tracks/                      # TrackDefinition, registry, build, surface sampler, route queries
  race/                        # race state machine, timing, checkpoints, progress, rules, spawning
  ai/                          # driver, target speed, traffic, recovery, rivals
  career/                      # instances, shop, economy, licenses, awards, championships
  persistence/                 # validated versioned settings/career/records/replay/track IO
  presentation/                # directional sprite, audio, VFX, camera, weather, lighting
  editor/                      # editor model, commands, tools, validation, overlay, preview
 shaders/
 tests/                        # headless unit/integration and manual test records
 tools/                        # asset manifest/import/validation, smoke runner
 docs/                         # implementation status, data specs, decisions
```

Avoid executable scripts in the transcript reference folder. Scene resources belong in scenes/data, not dynamically improvised node paths. Use exported typed node references or explicit dependency injection and assert required connections at initialization.

### 4.1 Autoload/service contract

| Service | Owns | Must not own |
|---|---|---|
| `GameState` / session router | selected IDs, typed pending `RaceConfig`, return route, app mode; one-shot scene transitions | live vehicle HP or mutable event timing, arbitrary metadata across unrelated runs |
| `Catalogs` | immutable loaded vehicle/part/track/event/rival definitions and ID resolution | player instance mutations |
| `Settings` | validated device bindings, audio/display/FX/assists; apply on startup | race results, career currency |
| `Career` | persistent owned instances, credits, unlocks, licenses, achievements, ledger, championship | sandbox ownership; UI nodes |
| `SaveStore` | checked atomic-ish writes with backup/recovery, schema migrations, file limits and errors | gameplay logic |
| `Music` | menu/race playlists, active stream/history, transition and controls | pause of race simulation |
| `SFX` | named streams, bounded pooled playback and buses | collision physics |
| `InputRouter` | player-device assignment, remaps, action snapshots and rumble dispatch | racing decisions, global input reads inside vehicle/AI |

Other services can be plain components, not every script an autoload. Ensure autoload registration and class names do not conflict. One source of truth for race and career mode.

### 4.2 Data contracts (define before building dependent features)

- `VehicleDefinition` (`Resource`): `vehicle_id`, display name, family, tags, livery definitions, collision bounds/mass/wheelbase, base `VehicleStats`, audio/VFX anchors. `LiveryDefinition`: stable ID, texture ref, verified frame descriptors, orientation and paint mask if available. `VehicleStats`: acceleration, brake/reverse, top speed, max reverse, steering limits and speed curve, lateral grip rate front/rear in s⁻¹ (handbrake reduces rear grip), drag/rolling, offroad retention, mass, gearing, nitro capacity/rate/boost, tire wear. Include defaults + validation. Never share mutable stats between racers.
- `VehicleInstance`: stable unique instance ID, vehicle/livery IDs, installed part IDs keyed by category, separately owned inventory, bounded tuning values (brake bias, steering sensitivity, final drive), wins/races/odometer. Runtime stats derived from immutable catalog + compatible parts + validated tuning in deterministic order; no scene refs in saves.
- `ControlIntent`: throttle [0,1], brake [0,1], steer [-1,1], optional absolute heading plus active flag, handbrake, boost, shift-up/down edge, reset edge. AI and local inputs implement the same provider interface. Pause/UI navigation use separate routing. Brake priority rules apply equally to AI and human.
- `RaceConfig`: unique run ID, context (`QUICK`, `CAREER`, `SANDBOX`, `CHAMPIONSHIP`, `TIME_TRIAL`, `TEST_DRIVE`, `LICENSE`, `LOCAL`), rule mode, track ID + content revision, ordered driver specs, player device IDs, event ID if applicable, weather/time-of-day, difficulty, laps/distance/time/score, assists/damage, seed, return target and reward eligibility. Resolve track defaults, then explicit choices, then event-locked rules; no TrackIO overwriting choices. Freeze a validated copy on launch; retry creates a new run ID with same config.
- `DriverSpec`: racer ID, display name, player slot or AI driver/rival ID, vehicle/livery/instance references or immutable build snapshot, grid slot, difficulty/skill. Use IDs, not node names.
- `VehicleController` typed (`CharacterBody2D`): `configure(spec, track_context, provider)`, `set_drive_enabled(bool)`, `reset_to(transform)`, `get_forward_vector()`, `get_telemetry()`, `apply_external_impulse(...)`. Read-only telemetry: speed/forward/lateral speed, heading, slip, current surface, nitro/tire, gear/RPM, brake state, drafting, damage. Signals for validated impact, drift, boost and telemetry changes. Keep VFX node references private. Controller is sole movement integrator.
- `TrackDefinition`: schema version, stable track ID/revision, name, closed/open, world scale, tile palette version, layers, props/hazards/pit records, path geometry, start and finish, ordered gates (IDs, widths, orientation, progress), grid slots or auto-grid settings, bounds, modes, default metadata. Custom track data is validated plain data, never arbitrary executable code or arbitrary resource path.
- `TrackContext`: immutable built track + `SurfaceSampler`, route projection and safe spawn/reset queries. Closed route wraps; open route clamps. Path, tile and prop coordinates consistently track-local, transformed by track root only once. Expose segment-aware projection for AI, minimap, rank and reset.
- `RacerProgress`: racer ID, checkpoint/sector expected, completed laps (starts at 0), start-crossed flag, last accepted gate/time, segment progress, status `GRID/ACTIVE/FINISHED/ELIMINATED/DNF`, finish order/time, valid lap flag, penalties, best lap/sector times. A separate immutable `RaceResult` contains all participants and classification, including P1/P2, reward eligibility, run ID, records, times/scores. No node objects in persisted results.
- `RaceRules` strategy interface: validate config and track compatibility; initialize, tick, process gate/impact/reset, score/classify, finish condition, result. Implement per mode rather than a global circuit script forcibly counting laps in drag/drift.
- `CareerProfile` versioned payload: credits, owned instances, inventory/unlocks, active vehicle ID, licenses with best medals, achievements, event progress, rival/championship IDs and standings, reward ledger, stats. Sandbox is an isolated ephemeral profile. Versioned `TrackRecord`, `GhostRecord`, `ReplayRecord` carry track revision, mode/rules/physics revision, vehicle build/livery, timed samples, stable IDs and validity flags.

### 4.3 Race scene and setup order

```text
RaceSession (authoritative race state machine + config)
  RaceWorld (Node2D, instantiated ONCE)
    Terrain / Road / Decoration (TileMapLayer nodes)
    RacingLine (Path2D)
    Checkpoints (Area2D gates)
    Props / Hazards / PitZones
    SkidMarks / FX world layers
    Racers (Vehicle instances)
    WorldEnvironment / CanvasModulate
  Viewport(s) + dedicated player camera(s) + per-player HUD(s)
  RaceRules / Timing / Standings / Recovery / ReplayRecorder
  Countdown / Pause / Results / Replay controls
```

Build track and collision layers → validate gates, path and grid → spawn/configure all racers/providers → register IDs and subscribe signals → prepare cameras/HUD, weather and audio → grid/countdown → running. Do not rely on parent `_ready()` after child nodes already tried to use unbuilt track. Initialize before enabling physics. Single-player can share the same viewport abstraction as split-screen. Use a camera owned by each view, not a `Camera2D` enabled on every vehicle. Race teardown cancels timers/listeners, cleans world/VFX and stops rumble. Every screen implements back/confirm focus and a safe return route.

## 5. Corrected implementation specifications

### 5.1 Vehicle handling, steering, surfaces (mandatory replacement of conflicting snippets)

Use one heading convention: radians measured from +X, `forward = Vector2.from_angle(heading)`, `right = Vector2(-forward.y, forward.x)`. Adopt a fixed 60 physics ticks/s baseline, evaluate higher rates only by tests. Retain world-space velocity across heading changes; project it into the **new** local basis before damping slip. Use new heading for visuals, body/collision shape, attachments, drafting and checkpoints. Choose exactly one body rotation scheme: rotate root/collision with physical heading (including art's reference offset), counter-rotate the sprite for atlas frame display plus optional residual; or leave root unrotated and rotate collision/attachments together. Prefer rotating the root, and test full rotations at cardinal and all frame headings; never apply full rotation to a pre-rotated frame twice.

Historical first-order baseline (not the implementation). Replace it with the complete two-axle model in `scripts/vehicle_model.gd` and Appendix A. Do not implement this simpler lateral damping model in parallel:

```text
intent = provider.sample_tick()
if !drive_enabled: velocity = zero; return after pre-start rev update
surface = sampler.sample_axles(vehicle_pose)
condition = wetness * surface wet-response; tire/damage modifiers applied once
steer = resolve_relative_or_absolute(intent, heading, signed_speed)
heading += steer * steer_rate(speed, wheelbase) * dt
fwd, right = basis(heading)
v_long = dot(world_velocity, fwd); v_lat = dot(world_velocity, right)
accel = engine torque, brakes, reverse state, assist and boost
v_long = integrate longitudinal acceleration and rolling/aero drag
v_lat *= exp(-lateral_grip_rate(surface, wetness, tires, handbrake) * dt)
v_long = enforce reverse limit and smooth top-speed constraint
velocity = fwd * v_long + right * v_lat
sweep motion with collision response and capped iterations; emit impacts
update tire wear, boost, telemetry and orientation; publish one tick snapshot
```

- Legacy `grip_asphalt` values near 1 are lateral *retention* in source code, contrary to comments. Replace with grip rate, measured decay and monotonic tuning. Handbrake lowers rear grip, loose/wet/low tires lower grip; no larger grip stat resulting in more slip. Provide continuous transition between surfaces. Start from L144–170 relative multipliers (asphalt 1/1/1; dirt .65/2.2/.82; grass .55/3/.72; sand .45/4.5/.58); convert retention to a bounded vehicle trait and preserve loose penalties even at highest trait. Empty/unknown tiles are explicit `OFF_TRACK`/non-road, not free asphalt. Terrain, road, hazards and pit zones are separate queries. Add axle markers to sample edge transitions. Set safe reset if outside playable bounds.
- Longitudinal force in px/s² and speed in px/s or explicitly convert to SI; use a single `meters_per_pixel` in track/vehicle scale for HUD km/h, drag distance and odometer (`speed_px_s * meters_per_pixel * 3.6`). Source .45 km/h/px/s and .1 m/px disagree; measure pack dimensions, pin scale and use consistently. Source presets are initial tuning, not verified realistic speeds. Keep scale fixed across competitive records or include revision.
- Brake wins over throttle when braking forward. Brake approaches zero without overshoot; reverse begins only near stop with explicit intent/short hold. Throttle while reversing transitions to stop first. Use speed-sensitive steering and sensible reverse steer in relative mode. Absolute stick uses deadzone, angle wrap, limited turn rate and neutral-stick heading retention. Keyboard remains relative unless deliberate alternative is implemented.
- Boost capacity baseline 100, drain 35/s, regen 8/s (source): recharge whenever inactive if enabled by mode, including normal throttle, not only coast. Clamp fuel, prevent input at zero, smooth speed cap rather than teleporting velocity. Model finite tire wear by slip, speed, braking and surface; show grip loss smoothly. Slipstream uses same-lane forward cone, heading, distance and line-of-sight, bounded aero drag reduction (not unconditional speed); disable for ghosts, stopped, eliminated or opposite-direction racers. Pit service at low speed in authorized zone, time cost, speed limit feedback, tire/boost replenishment and optional damage repair; no farming rewards/pit abuse.
- Collision layers separate static walls, dynamic props, racers, gates, hazards and presentation. `move_and_collide` uses displacement `velocity * dt`; compute normal component relative speed, restitution/tangential loss, bounded collision iterations and symmetric mass-aware car-to-car response; apply impulses to rigid tires deliberately. Avoid per-frame repeat damage, tunneling/rotation overlap and hardcoding one bounce for all. Avoid double applying collision impulse in two racers' ticks. Use swept gate tests for high speeds.
- Transmission uses actual gear ratios, final drive and wheel speed to compute RPM and torque multiplier; hysteresis and shift cooldown; neutral/reverse, manual vs auto and launch evaluated at GO once. No direct duplicate input reads in transmission, audio or lighting. Electric behavior uses verified definition, not unsupported mechanical gear assumptions. `brake_bias` affects front/rear braking/grip, not just a displayed slider. TCS and ABS use measured wheel-slip proxy/lock tendency; document simplified model. Steering assist and color racing line use route context, target speed and braking distance, not only current angle. All assists optional, record them if relevant to records.

### 5.2 Timing, gates, ranking and modes

`RaceSession` state transitions: `LOADING → GRID → COUNTDOWN → RUNNING → FINISH_PENDING → RESULTS → REPLAY/EXIT`; pause is a separate explicit state overlay. Test drive and time trial have explicit exit/end conditions. State owner controls inputs, timing, AI, audio and mode logic. GO at one simulation tick; no gates/lap count before GO. Race clock fixed-step elapsed; no time advancement during pause. HUD is read-only. Define race start and lap clock for grid behind start; first correct start crossing starts lap timing, no free lap, and total race time from GO includes launch. Time trial starts timing on first valid start crossing after ready.

Gate crossings require expected ordered gate and forward plane crossing within gate width, previous/current pose and direction; use `Area2D` as broadphase if helpful, not only `body_entered`. Gate start and finish distinct for open routes; closed start/finish gate index 0. Require enough valid sectors; reject reverse crossings, shortcuts and reset exploitation. Reset to last accepted safe slot behind next gate with clearance, reset velocity, invalidate current lap for records and apply configurable penalty. Never award gate credit on teleport. Wrong-way uses velocity/heading against segment-aware tangent with hysteresis.

Track progress uses accepted checkpoint interval + constrained path distance (open clamps, closed wraps within segment). Never use global nearest point alone at crossings/hairpins. Stable sorting by finished order, then progress with deterministic tie-break; eliminated/DNF separate. Keep simulating active rivals when player finishes until all finish or grace timeout. Results classify once; stable snapshot feeds career/championship/replay. Pause/retry/quit explicitly discard uncommitted runs.

| Rules | Required success condition and ranking |
|---|---|
| Circuit | All ordered laps; classify by actual finish order/time, then DNF progress; sectors and valid best lap |
| Time trial | Solo, completed valid laps, best lap and personal ghost; no AI collisions or career credit unless explicit license/event rules allow |
| Drift | Valid drift angle + speed + track progress; chain multiplier and grace; crash/reset invalidates unbanked chain; finite duration/laps; anti-donut/repeated-section scoring; bank eligible chain at finish; rank scores |
| Drag | Straight measured course, directional start and finish gates, signed longitudinal progress (no radial distance exploit); launch and shifts; no lateral driving shortcut; finish elapsed time |
| Elimination | Source baseline every 25 seconds after GO; remove last active racer from scoring AND collisions, preserve result slot, stop when one remains or player exits under defined rule |
| Rally P2P | Open ordered route, distinct finish, no modulo wrapping, sector/timed ranking, no repeated laps; reverse only if route safely rebuilt |
| License | Valid rule-specific time/score and course compliance; gold/silver/bronze thresholds (source National_D 18/21/25 sec are candidate values); persist best medal, unlock once |
| Test drive | Free practice on eligible track, timer optional; no career rewards, records or achievements by default; return to prior editor/shop/garage |

Track selector filters incompatible modes. Do not show rally on an invalid closed route or drag on arbitrary curved circuit. All mode rules have explicit terminal states and records keys. Multiplayer supports competitive modes when compatible; initial two-player circuit, then time/score modes with clear rules and UI; disable unsupported combinations with a reason rather than a broken button.

### 5.3 AI and rivals

Use one physics model for humans and AI. Route lookahead depends on speed/wheelbase, with cached segment-local progress; precompute curvature and safe target speed along path, brake before bends (not simultaneous throttle that bypasses braking), adjust wetness/tires/damage and traffic. Lane candidates within track width; use nearby racer spatial queries, overlap checks, race direction, lane change cooldown; no off-track shortcuts. Always reset every input field per tick. No boost flag carried through corners; seed rival variation at race start and decisions at stable intervals. Recovery state (`FOLLOW`, `AVOID`, `REVERSE`, `REJOIN`, `RESET`) detects stalled/progress loss only when running; avoid oscillating reverse steering; use safe reset and penalties for repeated failure. Difficulty baseline source .78/.92/1.04 is a target-speed skill factor (clamp input); vary anticipation/error and not impossible physics. Multiply rival skill/wet skill/difficulty once; do not overwrite rival skill each frame.

Preserve named rivals (source L1916–1932): Kenji Sato / Hachiroku; Elena Rossi / Italian Supercar; Marcus Vance / High Wing Muscle; Freya Lind / Group B; Diego Morales / Monster Pickup; Chloe Sterling / Stuttgart; Viktor Krol / Midnight Godzilla. Keep catalog skill/aggression/wet skill values as starting balance. Assign persistent IDs across championships, valid compatible vehicles/liveries, personalized overtaking and caution; use racer names only for display. Generate additional deterministic driver IDs if grid is larger than available unique rivals. Optional mechanical damage impacts engine/steering through controller; use relative impact speed, configurable thresholds, cooldown and visible feedback; repair and disabled-mode behavior consistent.

### 5.4 Garage, economy and career

- Career starts with 5,000 credits and a free choice of three D-class source starters. One-time starter transaction; active owned ID selected. Career menu must link garage/dealer, parts/tuning, events, licenses, championship, achievements and statistics. Add vehicle dealer/acquisition flow so owning 10 vehicles is reachable. Price/reward curves are **new balance data**, not specified in transcript; start configurable and test for solvency/no deadlock. Keep quick race selection and sandbox builds separate; never mutate career objects in sandbox. Quick race flows through track + vehicle/livery selection; all event launches build correct effective stats from the active instance every time, not stale starter state.
- Preserve eight named source parts and prices (L1447–1488); category enum engine, turbo, transmission, tires, suspension, weight, nitrous, drivetrain. Source has no transmission/drivetrain items despite categories: implement meaningful compatible parts for these or keep the categories inactive until real balance data exists. Store compatibility tags and one equipped part per slot, purchased inventory separately. Buying already owned/equipped is idempotent; allow re-equip and stock removal; no implicit selling or refund. Source electric exclusion and bike exclusions preserved and checked server-side/local domain logic, not UI only. Show before/after performance and class; tuning sliders bounded (`brake_bias` provisional .35–.65, steer sensitivity .75–1.25, final-drive modifier .85–1.15), validated on load and used in simulation. Clamp final stats once after deterministic accumulation.
- Source PR formula produces super 874/S, rally 770/A, muscle 782/A, offroad 682/B, bike 844/S, novelty 614/B (raw family presets), no D/C. Therefore the three starters are A, while first event is D. Replace with calibrated per-vehicle base data and normalized 100–999 rating using acceleration, max speed, braking, handling and grip; keep source D<460, C≥460, B≥580, A≥700, S≥820 as initial thresholds. Starter targets 350–440 PR; stock supercars can rank A/S; upgrades move classes in a meaningful way, including trade-offs. Run standardized performance scenarios and ensure no starter is excluded from first event, and a practical progression path through classes. Event rules explicitly define min/max or exact class, not an unused `car_class`; enforce on launch/retry.
- Source event examples: Tsukuba Club Cup (D, no license, 1500); Shuto C1 Midnight (B, National_D, 4000); Spa Endurance GP (S, Club_C, 9500). Preserve intended events and rewards as initial definitions, verify track IDs and licenses. No layouts/assets for real circuits supplied: build original asset-compatible tracks and use working names/track IDs pending approval of real-track reference/branding. Do not imply a real course exists because an event row names it. Define Club_C license and prerequisite path. Championship initially 3 varied rounds (asphalt GP, dirt rally, desert dunes; source paths are not actual scenes), points 25/18/15/12/10/8/6/4/2/1; stable rival lineup, validated round completion, final table, tie-breaks (wins then best finishes then stable ID), resume between rounds. Only once per valid run reward and progress via persistent ledger, bounded nonnegative currency and actual traveled distance. No result-award side effects on replay, reset, shop test, editor or quick race unless explicitly configured.
- Preserve achievements: First Checkered Flag (first win), Licensed Driver (first license; legacy ID `clean_sweep`), Sideways Legend (10k drift), Growing Garage (10 owned). Persist IDs with profile, grant once on verified result/domain event, no sandbox grants. License tests persist highest medal and enforce valid run; add missing Club_C definition and achievable track requirements.

### 5.5 Persistence and content registry

All writers report success/error; no `INF`/NaN in JSON (use null for absent record). Version, validate types/ranges and array size, reject unknown IDs or explicitly migrate. Generate collision-resistant instance/run/track IDs, do not use timestamp alone. Keep `user://` for mutable data; never write `res://` at runtime. Save to temp in same folder, flush/close, check all `Error` codes, preserve previous validated backup, recover on failed rename or invalid JSON; do not delete sole good file. Use canonical safe ID filenames, sanitized display names, no slash/`..` traversal; reject malformed import or oversized files. Write new state only after complete validation and avoid duplicate reward commits after crashes/reloads. Keep record and replay filenames segregated by track ID/revision, event/rules/physics revision, vehicle/build and assist policy; record comparisons use like-for-like keys. Custom tracks are local data, not code.

Proposed versioned paths (migrate legacy files, do not discard existing data): `user://career.json`, `settings.json`, `leaderboards.json`, `ghosts/<key>.json`, `replays/<id>.json` or bounded binary, `custom_tracks/<id>.json`. Save settings defaults from source (master .9, SFX .85, music .75, fullscreen false, vsync true, auto, relative, rumble/ABS/TCS/damage on), plus camera, input mapping, HUD, visual effects and accessibility. Sanitize types, clamp volumes/tuning; zero is true mute. Recovery UI distinguishes no save, corrupted save and IO error. All files test malformed/old version/newer unsupported version, restart and backup recovery. Track registry combines shipped and custom definitions; stock content exported through referenced resources/manifest. Missing dependency yields actionable validation issue; custom content cannot masquerade as shipped ID.

### 5.6 Track Editor and shared track pipeline

Do not create the full editor UI before the game fundamentals; build common track definitions, loader, validator and track preview utilities in RR-02. Full player-facing editor follows completed gameplay as requested; the internal Track Studio, route generator and atlas renderer now begin in RR-02. Editor uses one data model with commands; renderer and runtime both consume the same validated schema. Track geometry/metadata changes produce a revision hash for records. Track local transforms consistent across layers, props, gates, path and reference overlay. Save stable atlas/prop keys plus alternative/orientation IDs, not fragile integer IDs alone. Separate terrain, road and decor; map palette keys at build time. Include dimensions/bounds, tile scale, safe reset slots, per-mode compatibility, optional pit direction/area and gate widths. Metadata changes included in history.

- Tools: tile/prop palettes with thumbnails/categories, 1/3/5 brush, eraser (entity or layer-specific), bounded flood fill, path point add/edit/delete/reorder, checkpoint add/edit/delete/reorder and visible direction/width, prop placement/move/rotate, grid preview/manual override, zoom/pan, reference-image load/opacity/scale/position, day/weather/laps/mode metadata. Improvements: drag-to-paint interpolates between visited cells, selection/inspector, clear layer confirmation, unsaved-change prompt, explicit new/load/save/save-as, validation panel and controller-accessible navigation. Reference images are editor-only by default; accept local authorized images with size bounds, do not silently bundle external files.
- History: one command per brush stroke or transaction (old/new diffs, not full huge snapshots). Undo first action correctly, redo and clear redo after new edit, preserve metadata including name/weather/time, cap history baseline 50 commands + memory budget. Loading establishes new baseline or explicit undoable transaction. Ignore mouse/pad navigation over UI, honor event consumption, never paint through menus. Bounded fill requires explicit editable rectangle; use queue head index and refuse over-limit without partially committing. Clear previous nodes immediately from parent before rebuilding (then free deferred); incrementally update where practical.
- Validation: finite numbers, schema version, supported tile/prop IDs/alternatives, coordinate limits, path length >0, sufficient points, no duplicate/zero-length segments, correct closed/open path, exactly one designated start and finish arrangement, ordered gates oriented across route with valid width and safe crossing, path/gates on driveable surfaces, sufficient safe non-overlap grid slots with clearance, valid props/pits/hazards, track bounds and permitted modes. Limit tile count/path/entity counts (initial configurable budget e.g. 100k tiles and 5k props; measure), image size, JSON size and history memory. Bad track can save as **draft** with visible errors but cannot launch or become race-ready. Validate again at runtime. Unknown imported prop is error not silent omission.
- Grid: paired row spacing based on largest racer bounds and track width, no overlap or spawn in walls; starting positions behind start for circuit, behind start/at designated grid staging for open courses, not incorrectly 48 px ahead. Route projection uses track-local. Support variable grid count (source default 8) and show actual slot count. Reverse variant: new track ID, reverse path anchored to start, reorder gate IDs, rotate travel direction, recompute safe grid and pit/hazard rules, swap open start/finish, validate; do not simply reverse path and assume it remains safe. For open route require valid reverse staging; otherwise disable with explanation.
- Test drive launches a frozen track draft snapshot only after validation; return to editor with unsaved/selection state restored and no career changes. Quick race includes shipped and custom tracks. Custom edit/delete does not invalidate old record by overwrite; key by revision. Stock tracks immutable; duplicate into editor to modify.

### 5.7 Presentation, accessibility and performance

- 16-direction sprite: map physical heading to asset frame (angle offset and direction order from manifest); apply shortest residual ±half-step only if enabled, counter root rotation as needed. Attachments/shadow/collision use physical heading, not snapped image. Verify sprite orientation and wheel/bumper/exhaust alignment for each asset. Nearest neighbor texture filtering, crisp atlases and integer scaling where practical; avoid snapping collision positions. Smooth camera with look-ahead, speed zoom, shake clamp/decay, north-up, rotating, speed-zoom, track overview modes, split-screen-specific safe zoom. Reduced motion disables shake/chromatic distortion; no default aggressive blur. HUD isolated from world FX; high contrast labels, readable typography, color + text warnings, safe areas, 16:9 and other resolutions. Controller-first focus navigation, rebinding, deadzones and disconnect handling; keyboard support for every required screen.
- Skid marks pooled world-layer trails, correct coordinate conversion, segmented by surface, fade and cap per vehicle/global; bikes use appropriate wheel markers. Smoke/boost use verified animated sheets, tinted dust and independent trails in world space. Collision sparks and damage smoke optional, pooled, bounded. Surface transitions change SFX and particles. Engine loop RPM from transmission, idle/reverse/shift sound, tire slip by surface, per-player listener strategy and bounded AI voices. `Music` supports menu/race playlists, metadata, shuffle bag with history/no immediate repeat, next/prev, pause preference and empty/missing-track handling. SFX buses Master/Music/SFX (and optional Engine/UI), mute, volume persistence; rumble mapped to the player's assigned device only and stopped on pause/replay/scene exit/disconnect.
- Weather `clear/rain/random` resolved from seeded config; continuous wetness drying/wetting controls grip, tire/puddles/AI and material parameters consistently; explicit time-of-day; no global metadata overwritten by loader. Per-vehicle duplicated shader material or instance parameter where supported; verify paint mask excludes windows/decals/tires, hue/metallic and rain sheen. Do not use reversed-edge `smoothstep` (undefined behavior); replace with `1.0 - smoothstep(low, high, x)`. Compute frame UV from verified atlas region, not hardcoded sheet width. Wet track shader uses world/tile-consistent coordinates, stable patterned wetness, no obvious seams or flicker. Provide quality toggles.
- Desktop renderer target: start with Compatibility for the implementation laboratory and compare Forward+/HDR 2D after the local visual/performance gate. Do not force Forward+ on every device. Keep Compatibility low-spec profile with LDR/renderer-appropriate glow and optional no-FX path; HDR 2D unavailable in Compatibility, do not promise identical look. Use `WorldEnvironment` canvas background, appropriate canvas max layer, isolate HUD; HDR is internal, not requiring HDR display. Use headlight/tail/brake/underglow masks, controlled light counts, shadows. Mood presets from source (day, sunset, night, rally/desert as biome overrides) calibrated for readable driving. Optional localized heat haze, cloud/fog overlay and CRT; preserve UI and pixel clarity, no uncontrolled screen texture stacking; combine post-pass or use `BackBufferCopy` between overlapping screen-reading shaders; per-view screen effects in split-screen. Turn off expensive effects first on low quality. Avoid per-frame resource loads and per-racer screen post passes.
- Performance baseline proposed: 60 FPS target at 1080p single-player, 8 racers, typical shipped track on intended Windows desktop; 60 FPS target for laptop low profile and split-screen subject to measured hardware; report measured p95 frame times, physics time, memory and effects quality, not untested claims. Pool VFX/audio, cache route samples and catalog, avoid full scene-tree scans per frame, update rankings/minimap at appropriate rates, cap replay data. Stress-test long races and repeated transitions. No online requirement.

### 5.8 Ghost, replay, split-screen

- Ghost record: timestamped sample at t=0 then nominal 20 Hz (source .05 s), include actual timestamps for nonintegral sample intervals and last finish sample; track local pose, livery/frame/heading, build and record key; record only during valid lap after correct start, reset sample state per lap, no collisions/racer group/audio/hazards. At best lap save atomically and set ghost texture immediately; use versioned bounded data, interpolation of positions and wrap-aware angles. Playback starts with lap timer, hides outside range, invalid/unavailable file shows no ghost rather than crash. Pause freezes race and playback. Use same ghost record validity as leaderboard.
- Full replay captures stable racer ID → sample map, visibility/status, pose, sprite/boost/drift/surface and relevant event timeline/weather; record countdown if desired but mark time origin, actual timestamps, max size/duration. Playback uses **visual proxy world** or explicitly isolated replay scene; live race not running, no Career rewards, no gates/AI/hazard physics. Support play/pause, timeline seek, 0.5/1/2× speed, camera target switching, exit to results. End clamps and pauses, no ID shifts when eliminated/despawned, no invalid frame indexing. Save optional local replay with integrity/schema checks; session memory bounded.
- Split-screen: two `SubViewportContainer` + `SubViewport` views of one shared `World2D`, one RaceWorld instance, independent cameras (per viewport) and HUD layers. Share world intentionally before spawning, ensure non-zero sizes/resizing, one physics simulation, per-player camera effect/visibility and listener mix. No globally polled `Input.get_action_strength` in vehicles, HUD, audio, lighting or transmission. Input router uses device-specific events/snapshots, explicit controller join/slot selection, keyboard assigned P1 by default, two pads or keyboard+pad; isolate shifts/reset/rumble. Pause applies to shared session, individual result names/positions and winner; no blanket `not is_ai == YOU`. Test disconnect/reconnect, duplicate device rejection, UI focus and rematch. Local races default no career mutation or rewards, unless future explicit rules added.

## 6. Dependency-ordered milestones

Each milestone must have an implementation commit or recorded equivalent, test evidence, and a status of DONE / PARTIAL / BLOCKED. Do not treat the suggested phase numbers in Gemini as separate conflicting schedules. Follow these IDs. Reference snippets are numbered in `reference/SOURCE_INDEX.md`.

| ID | Build objective / deliverables | Depends on | Acceptance gate |
|---|---|---|---|
| RR-00 | Inventory workspace, installed Godot, asset report, licenses, actual source conflicts; set project structure, rendering/input/buses, CI/headless runner, docs/status, `.gdignore` references. | User inputs | Engine version logged, assets verified or explicit blockers, import clean when available, no speculative paths. |
| RR-01 | Catalog/resources + corrected vehicle core, unified intent/providers, one real Hachiroku (or verified chosen asset), atlas slicing, collision/markers, basic telemetry, relative/absolute steering, keyboard/pad. Test-only harness for math. | 00 | Real car drives with consistent heading, brake/reverse, drift vs grip, cap/boost; controller response and collision tests pass. |
| RR-02 | Track schema/registry/loader/surface sampler/path/gates/grid; build real asphalt test loop with grass/dirt/sand, barriers and tires from pack; original starter track and stage geometry. | 00,01 | Validated track from real assets; different surfaces affect handling correctly; path and grid correct; loader repeat no duplicates. |
| RR-03 | Single-player circuit lifecycle, AI spawn, countdown, lap/sector timing, directional anti-shortcut, standings, minimap, HUD, wrong way/reset, results/rematch/garage; basic menu/track+vehicle picker; full playable vertical slice. | 01,02 | Complete 3-lap 8-driver race, actual finish ordering, no lap cheats, repeat/retry/exit works. No editor required to start. |
| RR-04 | AI curvature/traffic/overtake/recovery, difficulty, seven rivals; transmission/assists, slipstream, tire wear, pits, damage, hazards; audio/rumble and pause/settings, skid/smoke/nitro/camera basics. | 03 | AI finishes representative courses, braking and reverse fixed; all aids/tuning inputs actual; pits/damage/wet-ready telemetry; correct controller feedback. |
| RR-05 | Rule strategies circuit/time trial/drift/drag/elimination/rally P2P; build stock mixed-surface and open/drag tracks from assets; selector compatibility, records, time trial ghost and results. | 03,04 | At least one valid stock track per required mode, all modes finish/classify and invalid laps cannot save records. |
| RR-06 | Career save/profile migration, starter garage, dealer, inventory/parts/tuning, performance classes, event browser/eligibility, licenses, achievements, championship 3 rounds; independent quick/sandbox/test flows. | 03,05 | D starter can enter first event, purchase/re-equip/restart works, no duplicate payout or sandbox leakage, championship stable/resumable. |
| RR-07 | Complete menu/screen navigation (including player setup and music), production local 2-player play, replay viewer, remaps/disconnect, accessibility. The shared-world and input architecture must already be proven in RR-03. | 03–06 | P1/P2 independent controls/camera/HUD/ranks; replay isolated; all screens usable with pad and keyboard. |
| RR-08 | Weather wetness integrated into handling/AI, day/sunset/night lighting, shadows/paint/wet shader, HDR/low profile, CRT/heat/fog/cloud, dynamic camera modes, audio playlists and VFX polish. | 04,07 | Dry/wet physics and shader agreement; real visual comparison in both render profiles; no HUD effects bleed; performance measured. |
| RR-09 | Full in-game editor: palettes, layer tools, path/gates/grid, props/hazards/pit, reference overlay, command history, IO/drafts, validation/reverse/test drive, custom selection; use shared RR-02 pipeline. | 02–08 | Create/save/load/reverse/test/race a custom circuit and open route; undo/redo all data; no malformed content or UI painting; return intact. |
| RR-10 | Integrate all flows, balance every vehicle and class, expand tracks/events from available assets, long-run/edge-case tests, accessibility/perf and Windows export/release docs. | 00–09 | All required test rows pass or explicitly approved deferral; stock + custom playable offline exported build; no parse errors, broken paths, missing authorized assets or unverified claims. |

### Content goals / provisional defaults

First playable shipped content: one asphalt GP circuit. Release minimum (new implementation target, not source promise): three authored closed circuits (asphalt GP, dirt rally, desert dunes), one safe open rally stage, one straight drag stage, a valid drift layout/event (may reuse compatible circuit), at least one verified track per event mode, compatible reverse variants. Author these with actual pack tiles; no generic solid-color shipping maps. Source references Tsukuba, Shuto C1 and Spa as event names only; exact real-world replication is not a requirement supported by supplied assets. Provide original working alternatives and clearly record mappings. Source default grid 8 and circuit 3 laps are initial configuration, not hard-coded limits. Provide configurable race count/laps and tested maximum; do not overcommit to arbitrary track counts. Expand vehicle variations from actual pack. Event economy, license threshold calibration, class balance and camera/FX presets require playtesting and may change within approved design.

### Work pattern per milestone

1. Read relevant source extracts and audit rows; inspect existing project and test state. Define smallest end-to-end acceptance slice.
2. Implement typed resources/scenes/scripts with real dependencies and explicit errors. Update contracts/data docs before callers diverge.
3. Run import, unit tests, targeted integration and smoke; manually verify feel/UI/art where required. Fix failures before marking done. Preserve test logs and actual commands.
4. Update source traceability and status (implemented features, test evidence, missing assets, decisions, next steps), checkpoint commit. Continue independent work if one feature is asset-blocked; no indefinite loops or destructive resets.

## 7. Engineering verification and release gate

See `TEST_MATRIX.md` for detailed test cases. Confirm `godot --version`, `godot --help` for the pinned executable; PowerShell example once the project/harness exists:

```powershell
$Godot = 'C:\path\to\Godot.exe' # replace with actual detected console/editor executable
& $Godot --version
& $Godot --headless --path . --editor --import
& $Godot --headless --path . --script res://tests/run_all.gd
& $Godot --headless --path . --quit-after 120
# after creating matching Windows Desktop export preset + installing templates:
& $Godot --headless --path . --export-release 'Windows Desktop' .\build\RetroRedline.exe
```

`tests/run_all.gd` must be implemented to exit nonzero on failure, never assumed to exist. Verify flag support against pinned Godot version (`--import` quits after importing; use `--editor --quit` as appropriate). Check process exit AND log for parse/script errors because an exit code alone may miss them. Build test fixture tracks/resources independent of licensed art, but acceptance of actual art/content requires pack. Verify all scenes load/instantiate with dependency injection, all `.tres` resources valid, exported PCK uses manifest assets. Run interactive and exported smoke on actual Windows device; headless cannot validate GPU shader visuals, controller hardware, frame rates or fun. Do not claim passed unless executed.

## 8. Official technical references checked during planning

These links are implementation references, not new game requirements. Match docs to pinned Godot version before using APIs:

- [TileMapLayer](https://docs.godotengine.org/en/stable/classes/class_tilemaplayer.html): single layers, tile data, alternative tiles, batched updates and coordinate limits.
- [DirAccess](https://docs.godotengine.org/en/stable/classes/class_diraccess.html): exported project resources can differ from raw source files; use catalog references/ResourceLoader.
- [CharacterBody2D movement](https://docs.godotengine.org/en/stable/tutorials/physics/using_character_body_2d.html): displacement and manual collision handling.
- [SubViewport](https://docs.godotengine.org/en/stable/classes/class_subviewport.html): independent rendered views and sizing/input considerations.
- [Renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) and [Environment/post-processing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html): HDR 2D renderer requirements and glow/UI isolation.
- [Screen-reading shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/screen-reading_shaders.html): overlapping passes need deliberate back-buffer handling.
- [Command line tutorial](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html): headless import/test/export flags.

## 9. Decisions made in this plan and unresolved inputs

**Preserved:** all user-approved features from transcript, Godot 4, pixel-art asset-driven design, 26 intended models, source handling families/parts/events/rivals/achievement names, career & sandbox, editor after gameplay. **Added/corrected:** explicit typed contracts, track schema and safe IO, stock tracks and working selection flow, dealer/inventory, calibrated D–S progression, actual race rules, direction/rotation/physics consistency, device-isolated local play, unified replay snapshots, accessibility, quality fallback and acceptance testing. These are engineering/balance proposals, not additional user quotes. Exact renderer, engine minor version, UI skin, pricing beyond source, track layouts, world scale, performance budgets and final balance are provisional until verified. The referenced GDD and original transcript package are not included in this turn; the supplied asset ZIP was inspected. Python tests passed; Godot has not been executed here. The IDE should complete and verify the fixes during implementation rather than treating snippets as drop-in source.


---

# Appendix A — Complete implementation source

The following are complete source-file listings of the delivered implementation, not truncated fragments. Copying individual snippets is discouraged: use the ZIP so paths and generated data are preserved. Generated JSON files (`data/asset_catalog.json`, track specs, tracks, registry) are included in the archive, and their complete generators are below. Original licensed art is imported locally.

## `project.godot`

```ini
; Open with Godot 4.4+ (recommend installed 4.7.x after actual compatibility check).
config_version=5
[application]
config/name="Retro Redline | Development Lab"
run/main_scene="res://main.tscn"
config/features=PackedStringArray("4.4", "GL Compatibility")
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
[physics]
common/physics_ticks_per_second=60
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
textures/default_filters/use_nearest_mipmap_filter=false
textures/canvas_textures/default_texture_filter=0
```

## `main.tscn`

```ini
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://scripts/main.gd" id="1"]
[node name="DevelopmentLab" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1")
```

## `export_presets.cfg`

```ini
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="data/*.json,data/**/*.json"
exclude_filter="tools/*,tests/*,docs/*,*.md,*.zip,.github/*"
export_path="build/RetroRedline.exe"
script_export_mode=2
[preset.0.options]
custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
codesign/enable=false
application/modify_resources=false
```

## `requirements.txt`

```text
Pillow>=10.0,<13
```

## `.gitignore`

```text
.godot/
assets/Wheels_in_pixels/
assets/generated/
build/
__pycache__/
.pytest_cache/
*.pyc
```

## `.github/workflows/validate.yml`

```yaml
name: Validate source and track data
on: [push, pull_request, workflow_dispatch]
jobs:
  python-tools:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: pip install -r requirements.txt
      - run: python tools/build_tracks.py && python tools/build_lab.py && python tools/build_registry.py
      - run: python -m unittest discover -s tests -p test_tools.py -v
```

## `tools/asset_studio.py`

```python
#!/usr/bin/env python3
"""Review actual cardinal sprite poses and edit geometry/orientation overrides. Run after import_assets.py."""
import json,math,tkinter as tk
from tkinter import ttk,messagebox
from PIL import Image,ImageTk,ImageDraw
from import_assets import ROOT,dump

class Review:
 def __init__(self,root):
  self.root=root;root.title('Retro Redline | Vehicle asset review');self.data=json.loads((ROOT/'data/asset_catalog.json').read_text())['vehicles'];self.path=ROOT/'data/asset_overrides.json';self.overrides=json.loads(self.path.read_text()) if self.path.exists() else {};self.id=tk.StringVar(value=sorted(self.data)[0]);self.livery=tk.StringVar(value='default');self.fields={};self.preview=None
  top=ttk.Frame(root);top.pack(fill='x');self.pick=ttk.Combobox(top,textvariable=self.id,values=sorted(self.data),state='readonly');self.pick.pack(side='left');self.pick.bind('<<ComboboxSelected>>',lambda e:self.select());self.paint=ttk.Combobox(top,textvariable=self.livery,state='readonly');self.paint.pack(side='left');self.paint.bind('<<ComboboxSelected>>',lambda e:self.draw())
  controls=ttk.Frame(root);controls.pack(fill='x');labels=['zero_deg','step_sign','length_px','width_px','front_axle_x','rear_axle_x','exhaust_x','headlights_x']
  for i,label in enumerate(labels):
   ttk.Label(controls,text=label).grid(row=i//4*2,column=i%4);v=tk.StringVar();self.fields[label]=v;ttk.Entry(controls,textvariable=v,width=13).grid(row=i//4*2+1,column=i%4)
  ttk.Button(top,text='Preview changes',command=self.draw).pack(side='left');ttk.Button(top,text='Save override',command=self.save).pack(side='left')
  self.canvas=tk.Canvas(root,width=1000,height=350,background='#373b45');self.canvas.pack(fill='both',expand=True);self.status=tk.StringVar();ttk.Label(root,textvariable=self.status).pack(fill='x');self.select()
 def select(self):
  v=self.data[self.id.get()];self.paint['values']=sorted(v['liveries']);self.livery.set('default');o=self.overrides.get(self.id.get(),{});l=v['liveries']['default'];size=o.get('size_px',v['size_px']);a={**v['anchors'],**o.get('anchors',{})};values=[o.get('zero_deg',l['zero_deg']),o.get('step_sign',l['step_sign']),*size,a['front_axle'][0],a['rear_axle'][0],a['exhaust'][0],a['headlights'][0]]
  for k,val in zip(self.fields,values):self.fields[k].set(str(val))
  self.draw()
 def values(self):
  v={k:float(x.get()) for k,x in self.fields.items()}
  if not all(math.isfinite(x) for x in v.values()) or v['step_sign'] not in (-1,1) or not(4<=v['length_px']<=64 and 2<=v['width_px']<=64):raise ValueError('Invalid orientation or dimensions')
  if v['rear_axle_x']>=v['front_axle_x']:raise ValueError('Rear axle must be behind front axle')
  return v
 def draw(self):
  try:
   v=self.values();l=self.data[self.id.get()]['liveries'][self.livery.get()];im=Image.open(ROOT/l['path'].removeprefix('res://')).convert('RGBA');fw,fh=l['frame_size'];zoom=4;out=Image.new('RGBA',(1000,350),'#373b45');d=ImageDraw.Draw(out)
   for j,heading in enumerate([0,90,180,-90]):
    index=round((heading-v['zero_deg'])/(v['step_sign']*22.5))%16;frame=im.crop((index*fw,0,(index+1)*fw,fh));frame=frame.resize((fw*zoom,fh*zoom),Image.Resampling.NEAREST);x=125+j*245;y=170;out.alpha_composite(frame,(round(x-frame.width/2),round(y-frame.height/2)));d.text((x-75,12),f'{heading:+d} deg / frame {index}',fill='white');a=math.radians(heading);f=(math.cos(a),math.sin(a));r=(-f[1],f[0]);L=v['length_px']*zoom/2;W=v['width_px']*zoom/2;pts=[(x+f[0]*i*L+r[0]*k*W,y+f[1]*i*L+r[1]*k*W) for i,k in [(1,1),(1,-1),(-1,-1),(-1,1),(1,1)]];d.line(pts,fill='#ffda72',width=2)
    for key,color in [('front_axle_x','#62eeff'),('rear_axle_x','#ffaa66'),('exhaust_x','#ff6868'),('headlights_x','#ffffff')]:
     ax=x+f[0]*v[key]*zoom;ay=y+f[1]*v[key]*zoom;d.ellipse((ax-4,ay-4,ax+4,ay+4),fill=color)
   self.preview=ImageTk.PhotoImage(out);self.canvas.delete('all');self.canvas.create_image(0,0,anchor='nw',image=self.preview);self.status.set('Yellow collision bounds; cyan front axle; orange rear axle; red exhaust; white headlights. Save then re-run importer.')
  except Exception as e:self.status.set(str(e))
 def save(self):
  try:
   v=self.values();self.overrides[self.id.get()]={'zero_deg':v['zero_deg'],'step_sign':int(v['step_sign']),'size_px':[v['length_px'],v['width_px']],'anchors':{k.removesuffix('_x'):[v[k],0] for k in ['front_axle_x','rear_axle_x','exhaust_x','headlights_x']}};dump(self.path,self.overrides);self.status.set('Saved data/asset_overrides.json; rerun importer to update runtime catalog.')
  except ValueError as e:messagebox.showerror('Invalid override',str(e))
if __name__=='__main__':
 root=tk.Tk();Review(root);root.mainloop()
```

## `tools/build_lab.py`

```python
from track_author import build,ROOT,dump
import hashlib,json
s=dict(id='vehicle_lab',name='Vehicle Laboratory',size=[160,82],closed=True,road_width=144,points=[[900,240],[2120,240],[2290,410],[2290,900],[2120,1070],[420,1070],[220,870],[220,440],[420,240]],surface='asphalt',ground='grass',modes=['circuit'])
t=build(s);t['props']=[]
# Rectangular dedicated test pads: actual atlas tile fill, explicit physics zones.
t['zones']=[{'name':'Skidpad','rect':[420,400,400,400],'surface':'asphalt','texture':'race_track_2'}, {'name':'Slalom','rect':[850,400,800,192],'surface':'asphalt','texture':'race_track_2'}, {'name':'Dirt','rect':[850,650,240,260],'surface':'dirt','texture':'dirt_1'}, {'name':'Sand','rect':[1100,650,240,260],'surface':'sand','texture':'sand'}, {'name':'Grass','rect':[1350,650,240,260],'surface':'grass','texture':'grass3'}]
t['stations']=[{'name':'Acceleration straight','p':[420,240],'heading':0.0},{'name':'Braking straight','p':[1700,240],'heading':0.0},{'name':'Skidpad','p':[620,580],'heading':0.0},{'name':'Slalom','p':[900,500],'heading':0.0},{'name':'Dirt','p':[900,750],'heading':0.0},{'name':'Sand','p':[1150,750],'heading':0.0},{'name':'Grass','p':[1400,750],'heading':0.0}]
for x in range(960,1570,96):t['props'].append({'kind':'tire','p':[x,475 if x%192==0 else 525]})
t.pop('revision',None);t['revision']=hashlib.sha256(json.dumps(t,sort_keys=True,separators=(',',':')).encode()).hexdigest()[:16]
dump(ROOT/'data'/'tracks'/'vehicle_lab.json',t)
```

## `tools/build_registry.py`

```python
from track_author import ROOT,dump,validate
import json
if __name__=='__main__':
 rows=[]
 for p in sorted((ROOT/'data/tracks').glob('*.json')):
  t=json.loads(p.read_text());validate(t);assert p.stem==t['id'];rows.append({'id':t['id'],'name':t['name'],'modes':t['modes'],'revision':t['revision']})
 dump(ROOT/'data/track_registry.json',{'schema':1,'tracks':rows});print('Registered',len(rows),'tracks')
```

## `tools/build_tracks.py`

```python
from track_author import build, reverse, stats, ROOT, dump
SPECS=[
 dict(id='redline_gp',name='Redline GP',size=[100,72],closed=True,road_width=128,points=[[620,240],[1150,240],[1360,450],[1360,780],[1150,970],[420,970],[210,780],[210,450],[420,240]],surface='asphalt',ground='grass',pits=[{'rect':[810,185,120,28]}]),
 dict(id='copper_rally',name='Copper Rally',size=[100,72],closed=True,road_width=128,points=[[600,220],[1120,220],[1360,460],[1300,820],[1100,970],[450,930],[210,690],[230,430],[410,220]],surface='dirt',ground='grass',ground_texture='grass2'),
 dict(id='desert_dunes',name='Desert Dunes',size=[100,72],closed=True,road_width=144,points=[[590,240],[1120,240],[1360,480],[1320,800],[1100,970],[420,970],[210,740],[210,450],[420,240]],surface='sand',ground='sand',ground_texture='sand_clean',road_texture='sand'),
 dict(id='ridge_stage',name='Ridge Stage',size=[120,72],closed=False,road_width=128,points=[[350,280],[780,280],[1120,590],[1450,850],[1630,850]],surface='dirt',ground='grass',modes=['rally']),
 dict(id='quarter_mile',name='Quarter Mile',size=[180,36],closed=False,road_width=128,points=[[350,288],[2361.68,288]],surface='asphalt',ground='grass',ground_texture='grass3',modes=['drag'])]
if __name__=='__main__':
 for s in SPECS:
  dump(ROOT/'data'/'track_specs'/(s['id']+'.json'),s)
  t=build(s);dump(ROOT/'data'/'tracks'/(t['id']+'.json'),t);print(t['id'],stats(t))
  if t['closed']:
   r=reverse(t);dump(ROOT/'data'/'tracks'/(r['id']+'.json'),r)
```

## `tools/import_assets.py`

```python
#!/usr/bin/env python3
"""Inspect original ZIP, generate deterministic runtime catalog, thumbnails, and atlas mappings.
Requires Pillow. Never modifies original images; extracts only expected PNG files.
"""
import argparse, hashlib, io, json, zipfile
from pathlib import Path, PurePosixPath
from collections import Counter
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PACK = 'Wheels_in_pixels'
FAMILIES = {
 'super': 'Formula_Grand_Prix Italian_Supercar_87 Stuttgart_91 Hyper_Electric_Future Retro_Wedge_70s Open_Wheel_Roadster',
 'rally': 'Group_B_Legend Hachiroku_Drifter Compact_Rally_Hatch Tiny_British_Hot_Hatch Midnight_Godzilla',
 'muscle': 'High_Wing_Muscle Pony_Fastback_70s Classic_Mako_Vette Classic_Bug',
 'offroad': 'Modern_Monster_Pickup Heavy_Tactical_SUV Military_Luxury_4x4 Polygon_Truck',
 'bike': 'Bologna_Superbike Dirt_Mud_Bike Iron_Chopper Classic_Italian_Scooter',
 'novelty': 'Grand_Royalty_Limo Vintage_Fins_Limousine TukTuk_Utility_3W'}
# mass kg, maximum m/s, engine acceleration m/s², brake m/s², dry mu, front mass fraction, drive front fraction,
# max steering degrees, downforce coefficient, price, provisional rating. Authored game balance, not manufacturer specifications.
SPECS = {
 'Formula_Grand_Prix':(720,69,15,15,1.42,.45,0,26,.0018,85000,910),
 'Italian_Supercar_87':(1280,58,10,11,1.19,.44,0,31,.0005,51000,770),
 'Stuttgart_91':(1370,54,9.5,10.5,1.17,.42,0,32,.0003,42000,730),
 'Hyper_Electric_Future':(2050,72,14,13,1.28,.49,.50,29,.0008,99000,950),
 'Retro_Wedge_70s':(1250,47,7.2,8.8,1.02,.43,0,33,.0001,26000,620),
 'Open_Wheel_Roadster':(820,48,9,10,1.21,.49,0,35,.0003,29000,680),
 'Group_B_Legend':(1050,49,10,10,1.12,.53,.50,34,.0002,34000,720),
 'Hachiroku_Drifter':(980,39,6.3,8.1,1.00,.53,0,39,0,12000,515),
 'Compact_Rally_Hatch':(930,31,5,7.2,.96,.60,.70,37,0,6500,405),
 'Tiny_British_Hot_Hatch':(760,29,4.7,7,.99,.63,1,40,0,5700,390),
 'Midnight_Godzilla':(1530,57,10,11,1.17,.55,.40,32,.0003,55000,800),
 'High_Wing_Muscle':(1620,51,8.4,8.4,.98,.56,0,31,.0002,31000,650),
 'Pony_Fastback_70s':(1480,43,7.4,8,.96,.57,0,33,0,21000,570),
 'Classic_Mako_Vette':(1520,49,8,8.7,1.02,.51,0,33,0,29000,635),
 'Classic_Bug':(810,27,4.2,6.7,.91,.40,0,38,0,4500,355),
 'Modern_Monster_Pickup':(2450,36,6,7.8,.98,.54,.50,33,0,26000,540),
 'Heavy_Tactical_SUV':(2900,32,4.8,6.8,.93,.57,.50,30,0,22000,475),
 'Military_Luxury_4x4':(2200,35,5.6,7.6,.98,.56,.50,34,0,24000,520),
 'Polygon_Truck':(1900,38,6.1,7.8,.97,.55,.50,32,0,25000,550),
 'Bologna_Superbike':(225,59,12,11,1.14,.49,0,28,.0001,25000,780),
 'Dirt_Mud_Bike':(135,35,7.5,8,1.04,.47,0,39,0,9000,490),
 'Iron_Chopper':(330,35,5.4,7,.90,.44,0,26,0,10000,455),
 'Classic_Italian_Scooter':(125,23,3.5,6,.91,.51,0,40,0,3200,310),
 'Grand_Royalty_Limo':(2750,31,4,6.6,.88,.52,0,25,0,18000,440),
 'Vintage_Fins_Limousine':(2300,35,5,6.8,.89,.54,0,28,0,19000,485),
 'TukTuk_Utility_3W':(460,19,3.1,5.8,.83,.44,0,42,0,2800,260),
}
FAMILY = {v:k for k, ids in FAMILIES.items() for v in ids.split()}
# Screen radians: +X right, +Y down. Decreasing heading as frame index increases.
# Default sheets inspected at cardinal views; compact starts right. All editable in overrides.
ZERO_DEG = {'Compact_Rally_Hatch':0}
# N,E,S,W,NE,SE,SW,NW bit masks. Measured on race_track_1 16px cells, including corner variants.
ROAD_MASKS = [
 [4,6,14,12,143,46,78,31,38,111,110,76],
 [5,7,15,13,39,127,239,77,55,95,None,207],
 [1,3,11,9,23,191,223,141,63,255,175,205],
 [0,2,10,8,79,27,139,47,19,155,159,137]]

def dump(path, data):
 path.parent.mkdir(parents=True, exist_ok=True)
 path.write_text(json.dumps(data, indent=2, sort_keys=True)+'\n',encoding='utf-8')

def inspect_pack(zip_path, root=ROOT, extract=True):
 catalog={'schema':1,'pixels_per_meter':5.0,'vehicles':{},'textures':{},'road_masks':{},'tile_size':16}
 out=root/'assets'/PACK
 overrides_path=root/'data'/'asset_overrides.json'
 overrides=json.loads(overrides_path.read_text()) if overrides_path.exists() else {}
 with zipfile.ZipFile(zip_path) as z:
  if z.testzip() is not None: raise ValueError('ZIP CRC failure')
  entries=[i for i in z.infolist() if not i.is_dir()]
  if len(entries)>2000 or sum(i.file_size for i in entries)>100_000_000: raise ValueError('Archive limit exceeded')
  seen=set()
  for entry in sorted(entries,key=lambda e:e.filename):
   name=entry.filename; p=PurePosixPath(name)
   if p.is_absolute() or '..' in p.parts or '\\' in name or p.parts[0]!=PACK or name in seen: raise ValueError(f'Unsafe or duplicate path: {name}')
   seen.add(name)
   if p.suffix.lower()!='.png': continue
   raw=z.read(entry); im=Image.open(io.BytesIO(raw)).convert('RGBA'); w,h=im.size
   if w*h>2_000_000: raise ValueError(f'Oversize texture {name}')
   rel='/'.join(p.parts[1:]); path='res://assets/'+name
   catalog['textures'][rel]={'path':path,'size':[w,h],'sha256':hashlib.sha256(raw).hexdigest()}
   if extract:
    dst=out.joinpath(*p.parts[1:]); dst.parent.mkdir(parents=True,exist_ok=True)
    if dst.exists() and dst.read_bytes()!=raw: raise ValueError(f'Refusing to overwrite changed asset: {dst}')
    dst.write_bytes(raw)
   if p.parts[1] not in ('Cars','Bikes'): continue
   vid=p.parts[2]
   if vid not in SPECS: raise ValueError(f'Unknown vehicle {vid}')
   if (w,h) not in ((736,54),(736,55),(512,32)): raise ValueError(f'Unexpected sheet {name}: {w}x{h}')
   fw=w//16; zero=float(overrides.get(vid,{}).get('zero_deg',ZERO_DEG.get(vid,90)))
   step=int(overrides.get(vid,{}).get('step_sign',-1)); assert step in (-1,1)
   bbs=[]
   for i in range(16):
    bb=im.crop((i*fw,0,(i+1)*fw,h)).getchannel('A').getbbox()
    if not bb: raise ValueError(f'Blank frame {name}:{i}')
    bbs.append(list(bb))
   # Find horizontal cardinal, get approximate silhouette from that pose. Shadow/perspective may inflate bbox.
   right_idx=round((0-zero)/(step*22.5))%16; bb=bbs[right_idx]
   length=max(8,bb[2]-bb[0]); width=max(4,bb[3]-bb[1]); mass,top,acc,brake,mu,front,drive,steer,down,price,rating=SPECS[vid]
   v=catalog['vehicles'].setdefault(vid,{'id':vid,'family':FAMILY[vid],'liveries':{},'stats':{'mass':mass,'top':top,'accel':acc,'brake':brake,'mu':mu,'front_weight':front,'front_drive':drive,'steer_deg':steer,'downforce':down,'price':price,'rating':rating,'electric':vid=='Hyper_Electric_Future','bike':FAMILY[vid]=='bike','loose_grip':1.25 if FAMILY[vid] in ('rally','offroad') or vid=='Dirt_Mud_Bike' else 1.0}})
   key='default' if p.stem==vid else p.stem.removeprefix(vid+'_')
   v['liveries'][key]={'path':path,'frame_size':[fw,h],'zero_deg':zero,'step_sign':step,'alpha_bounds':bbs,'right_frame':right_idx}
   if key=='default':
    v['size_px']=overrides.get(vid,{}).get('size_px',[round(length*.90,2),round(width*.75,2)])
    v['stats']['wheelbase']=round(max(1.0,length/5*.64),3)
    v['anchors']={'front_axle':[length*.32,0],'rear_axle':[-length*.32,0],'exhaust':[-length*.48,0],'headlights':[length*.45,0]}
    v['anchors'].update(overrides.get(vid,{}).get('anchors',{}))
    if overrides.get(vid,{}).get('anchors'):
     v['stats']['wheelbase']=round(max(1.0,(v['anchors']['front_axle'][0]-v['anchors']['rear_axle'][0])/5.0),3)
    if extract:
     thumb=root/'assets'/'generated'/(vid+'.png'); thumb.parent.mkdir(parents=True,exist_ok=True)
     im.crop((right_idx*fw,0,(right_idx+1)*fw,h)).save(thumb)
     v['thumbnail']='res://assets/generated/'+thumb.name
  catalog['readme']=z.read(PACK+'/README_Grid_Sizes.txt').decode('utf-8-sig').strip()
 if set(catalog['vehicles'])!=set(SPECS): raise ValueError('Roster differs from expected pack; update definitions explicitly')
 for v in catalog['vehicles'].values():
  if 'default' not in v['liveries']: raise ValueError('Missing default livery '+v['id'])
  # The body geometry is authored, not inferred independently per paint scheme.
 for y,row in enumerate(ROAD_MASKS):
  for x,mask in enumerate(row):
   if mask is not None: catalog['road_masks'][str(mask)]=[x,y]
 assert len(catalog['road_masks'])==47
 catalog['counts']={'vehicles':len(catalog['vehicles']),'liveries':sum(len(v['liveries']) for v in catalog['vehicles'].values()),'textures':len(catalog['textures'])}
 return catalog

def main():
 p=argparse.ArgumentParser();p.add_argument('zip',type=Path);p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--audit-only',action='store_true');a=p.parse_args()
 c=inspect_pack(a.zip,a.root,not a.audit_only); dump(a.root/'data'/'asset_catalog.json',c); print(json.dumps(c['counts'],indent=2))
if __name__=='__main__':main()
```

## `tools/track_author.py`

```python
#!/usr/bin/env python3
"""Deterministic authoring: editable centerline -> 16px surface mask, terrain atlas, grid, gates and barriers."""
import argparse, json, math, hashlib, random, re
from collections import deque
from pathlib import Path
from import_assets import ROOT, dump, ROAD_MASKS
TILE=16
MASK_TO_ATLAS={m:[x,y] for y,row in enumerate(ROAD_MASKS) for x,m in enumerate(row) if m is not None}
DIRS=[(0,-1),(1,0),(0,1),(-1,0)]; DIAGS=[(1,-1),(1,1),(-1,1),(-1,-1)]
def mask_at(cells,x,y):
 e=[(x+dx,y+dy) in cells for dx,dy in DIRS]; m=sum(1<<i for i,b in enumerate(e) if b)
 for i,(dx,dy) in enumerate(DIAGS):
  if e[i] and e[(i+1)%4] and (x+dx,y+dy) in cells:m|=1<<(4+i)
 return m

def length(a,b):return math.dist(a,b)
def segments(points,closed):return list(zip(points,points[1:]+(points[:1] if closed else [])))
def distance(p,a,b):
 dx=b[0]-a[0];dy=b[1]-a[1];t=max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy)))
 return math.hypot(p[0]-a[0]-dx*t,p[1]-a[1]-dy*t)
def at_distance(segs,s):
 for a,b in segs:
  l=length(a,b)
  if s<=l:
   t=max(0,min(1,s/l));return [a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t],math.atan2(b[1]-a[1],b[0]-a[0])
  s-=l
 a,b=segs[-1];return list(b),math.atan2(b[1]-a[1],b[0]-a[0])
def build(spec):
 points=spec['points'];closed=bool(spec['closed']);width=float(spec['road_width']);w,h=spec['size'];seed=spec.get('seed',1)
 if not re.fullmatch(r'[A-Za-z0-9_-]{1,80}',spec['id']):raise ValueError('Invalid track ID')
 if not (8<=w<=256 and 8<=h<=256 and 48<=width<=240 and 2<=len(points)<=256 and (not closed or len(points)>=3)):raise ValueError('Invalid authoring dimensions')
 if any(len(p)!=2 or not all(math.isfinite(c) for c in p) or not(width/2+TILE<=p[0]<=w*TILE-width/2-TILE and width/2+TILE<=p[1]<=h*TILE-width/2-TILE) for p in points):raise ValueError('Centerline outside safe track bounds')
 segs=segments(points,closed)
 if any(length(a,b)<1 for a,b in segs):raise ValueError('Zero-length route segment')
 total=sum(length(a,b) for a,b in segs)
 road={(x,y) for y in range(h) for x in range(w) if min(distance(((x+.5)*TILE,(y+.5)*TILE),a,b) for a,b in segs)<=width/2}
 if not road:raise ValueError('Empty road')
 # Separate background and road. Surfaces match collision/handling, not the visual palette.
 surface=spec.get('surface','asphalt');ground=spec.get('ground','grass'); valid={'asphalt','dirt','sand','grass'}
 if surface not in valid or ground not in valid:raise ValueError('Unknown surface')
 texture=spec.get('road_texture',{'asphalt':'race_track_1','dirt':'race_track_3','sand':'sand_clean','grass':'grass'}[surface]); ground_tex=spec.get('ground_texture',{'asphalt':'race_track_2','dirt':'dirt_1','sand':'sand','grass':'grass'}[ground]); allowed={ 'race_track_1','race_track_2','race_track_3','grass','grass2','grass3','dirt_1','dirt_2','sand','sand_clean'}
 if texture not in allowed or ground_tex not in allowed:raise ValueError('Unknown atlas')
 gates=[]; gate_count=max(4,min(24,int(total/140))) if closed else max(2,min(24,int(total/140)+1))
 for i in range(gate_count):
  s=total*i/(gate_count if closed else gate_count-1);p,heading=at_distance(segs,s);gates.append({'id':i,'p':p,'heading':heading,'width':width*.84,'distance':s})
 # Open course needs staging behind start along first segment, which remains road via explicit extension.
 grid=[];count=int(spec.get('grid_count',8));spacing=38;lane=20
 if not 1<=count<=16:raise ValueError('Grid count outside bounds')
 for i in range(count):
  back=32+(i//2)*spacing
  if closed:p,angle=at_distance(segs,total-back)
  else:
   p0,angle=at_distance(segs,0);p=[p0[0]-math.cos(angle)*back,p0[1]-math.sin(angle)*back]
  offset=(-1 if i%2==0 else 1)*lane
  p=[p[0]-math.sin(angle)*offset,p[1]+math.cos(angle)*offset];grid.append({'p':p,'heading':angle})
  if not closed:
   for yy in range(math.floor((p[1]-30)/TILE),math.ceil((p[1]+30)/TILE)):
    for xx in range(math.floor((p[0]-30)/TILE),math.ceil((p[0]+30)/TILE)):
     if 0<=xx<w and 0<=yy<h:road.add((xx,yy))
 # Include continuous open-course staging and a runoff beyond finish.
 if not closed:
  a=points[0];ang=gates[0]['heading'];b=[a[0]-math.cos(ang)*(50+count//2*spacing),a[1]-math.sin(ang)*(50+count//2*spacing)]
  end=points[-1];ea=gates[-1]['heading'];b2=[end[0]+math.cos(ea)*64,end[1]+math.sin(ea)*64]
  for y in range(h):
   for x in range(w):
    p=((x+.5)*TILE,(y+.5)*TILE)
    if min(distance(p,a,b),distance(p,end,b2))<=width/2:road.add((x,y))
 tiles=[[x,y,*MASK_TO_ATLAS[mask_at(road,x,y)]] for x,y in sorted(road,key=lambda c:(c[1],c[0]))]
 # Edge barrier suggestions only; no blockage on road. Actual collision must be checked in engine.
 props=[];rng=random.Random(seed)
 for x,y in sorted(road):
  if (x,y-1) not in road and rng.random()<.18 and y>1:props.append({'p':[(x+.5)*TILE,(y-.5)*TILE],'kind':'tire'})
 # Optional manual barrier brush and surface paint overrides from the studio.
 for b in spec.get('barriers',[]):
  if not (len(b)==3 and all(math.isfinite(a) for a in b)):raise ValueError('Invalid barrier')
  props.append({'kind':'barrier','p':b[:2],'heading':b[2]})
 paints=spec.get('paint_cells',[])
 if len(paints)>w*h or any(len(p)!=3 or not(0<=p[0]<w and 0<=p[1]<h) or p[2] not in valid for p in paints):raise ValueError('Invalid paint cell')
 track={'schema':1,'id':spec['id'],'name':spec['name'],'size':[w,h],'closed':closed,'width':width,'surface':surface,'ground':ground,'road_texture':texture,'ground_texture':ground_tex,'points':points,'length_px':total,'gates':gates,'grid':grid,'tiles':tiles,'props':props,'modes':spec.get('modes',['circuit','time_trial','drift','elimination'] if closed else ['rally','drag']),'author_spec':spec,'paint_cells':paints}
 if spec.get('pits'):track['pits']=spec['pits']
 validate(track);track['revision']=hashlib.sha256(json.dumps(track,sort_keys=True,separators=(',',':')).encode()).hexdigest()[:16];return track

def intersects(a,b,c,d):
 def cross(p,q,r):return (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0])
 return cross(a,b,c)*cross(a,b,d)<0 and cross(c,d,a)*cross(c,d,b)<0

def validate(t):
 w,h=t['size'];cells={(r[0],r[1]) for r in t['tiles']}
 if not cells or len(cells)!=len(t['tiles']) or any(not(0<=x<w and 0<=y<h) for x,y in cells):raise ValueError('Invalid cells')
 for x,y,ax,ay in t['tiles']:
  if [ax,ay]!=MASK_TO_ATLAS[mask_at(cells,x,y)]:raise ValueError('Invalid road atlas mapping')
 for paint in t.get('paint_cells',[]):
  if len(paint)!=3 or not(0<=paint[0]<w and 0<=paint[1]<h) or paint[2] not in ('asphalt','dirt','sand','grass'):raise ValueError('Invalid painted surface')
 for pit in t.get('pits',[]):
  a=pit['rect']
  if len(a)!=4 or min(a[2:])<=0 or not(0<=a[0]<a[0]+a[2]<=w*TILE and 0<=a[1]<a[1]+a[3]<=h*TILE):raise ValueError('Invalid pit bounds')
 for p in t.get('props',[]):
  if p['kind'] not in ('tire','barrier') or not(0<=p['p'][0]<w*TILE and 0<=p['p'][1]<h*TILE):raise ValueError('Invalid prop')
 visited={next(iter(cells))};q=deque(visited)
 while q:
  x,y=q.popleft()
  for dx,dy in DIRS:
   n=(x+dx,y+dy)
   if n in cells and n not in visited:visited.add(n);q.append(n)
 if visited!=cells:raise ValueError('Disconnected road')
 def onroad(p):return (int(p[0]//TILE),int(p[1]//TILE)) in cells
 if any(not onroad(g['p']) for g in t['gates']+t['grid']):raise ValueError('Grid or gate off road')
 for i,g in enumerate(t['grid']):
  if any(length(g['p'],h2['p'])<28 for h2 in t['grid'][:i]):raise ValueError('Overlapping grid')
 for g in t['gates']:
  for sign in (-1,1):
   p=g['p'];a=g['heading'];d=g['width']*.5*sign
   if not onroad([p[0]-math.sin(a)*d,p[1]+math.cos(a)*d]):raise ValueError('Gate endpoint off road')
 if 'drag' in t['modes'] and (t['closed'] or len(t['points'])!=2):raise ValueError('Drag requires straight open course')
 if t['closed'] and any(m in t['modes'] for m in ('drag','rally')):raise ValueError('Open-mode mismatch')
 if not t['closed'] and any(m in t['modes'] for m in ('circuit','elimination')):raise ValueError('Closed-mode mismatch')
 # Near crossings and shortcuts need manual review; flag non-adjacent segments with close approaches.
 segs=segments(t['points'],t['closed'])
 for i,(a,b) in enumerate(segs):
  for j,(c,d) in enumerate(segs):
   if j<=i+1 or (t['closed'] and i==0 and j==len(segs)-1):continue
   if intersects(a,b,c,d) or min(distance(a,c,d),distance(b,c,d),distance(c,a,b),distance(d,a,b))<t['width']*.65:raise ValueError('Potential route overlap/shortcut')
 return True

def reverse(t):
 s=dict(t['author_spec']);p=s['points'];s['points']=[p[0]]+list(reversed(p[1:])) if s['closed'] else list(reversed(p));s['id']+='_reverse';s['name']+=' Reverse';return build(s)

def stats(t):return {'length_m':round(t['length_px']/5,1),'road_cells':len(t['tiles']),'gates':len(t['gates']),'grid_slots':len(t['grid']),'corners':len(t['points'])-(0 if t['closed'] else 2),'surface':t['surface']}

def main():
 p=argparse.ArgumentParser();p.add_argument('spec',type=Path);p.add_argument('output',type=Path);p.add_argument('--reverse',action='store_true');a=p.parse_args();t=build(json.loads(a.spec.read_text()));t=reverse(t) if a.reverse else t;dump(a.output,t);print(json.dumps(stats(t),indent=2))
if __name__=='__main__':main()
```

## `tools/track_studio.py`

```python
#!/usr/bin/env python3
"""Internal authoring UI: edit real track specs, preview the actual atlas, validate and export.
Left click adds points; drag an existing point; right click deletes. Changes are undoable.
"""
import copy, json, tkinter as tk
from tkinter import ttk, filedialog, messagebox
from pathlib import Path
from PIL import Image, ImageTk, ImageDraw
from track_author import ROOT,build,reverse,stats,dump

class Studio:
 def __init__(self,root):
  self.root=root;root.title('Retro Redline | Track Studio');self.spec=json.loads((ROOT/'data/track_specs/redline_gp.json').read_text());self.history=[];self.redo=[];self.drag=None;self.reference=None;self.preview_photo=None;self.track=None;self.scale=.65
  toolbar=ttk.Frame(root);toolbar.pack(fill='x')
  for label,fn in [('Open',self.open),('Save spec',self.save_spec),('Build preview',self.generate),('Export track',self.export),('Reverse',self.reverse),('Undo',self.undo),('Redo',self.redo_action),('Reference',self.load_reference),('Clear reference',self.clear_reference)]:ttk.Button(toolbar,text=label,command=fn).pack(side='left')
  controls=ttk.Frame(root);controls.pack(fill='x')
  self.name=tk.StringVar();self.ident=tk.StringVar();self.width=tk.StringVar();self.surface=tk.StringVar();self.closed=tk.BooleanVar();self.status=tk.StringVar();self.tool=tk.StringVar(value="Route");self.paint=tk.StringVar(value="dirt");self.last_brush=None
  for label,var in [('ID',self.ident),('Name',self.name),('Width px',self.width)]:ttk.Label(controls,text=label).pack(side='left');ttk.Entry(controls,textvariable=var,width=17).pack(side='left')
  ttk.Combobox(controls,textvariable=self.surface,values=['asphalt','dirt','sand','grass'],state='readonly',width=9).pack(side='left');ttk.Checkbutton(controls,text='Closed',variable=self.closed).pack(side='left');ttk.Button(controls,text='Apply settings',command=self.apply).pack(side='left')
  brush=ttk.Frame(root);brush.pack(fill="x");ttk.Label(brush,text="Tool").pack(side="left");ttk.Combobox(brush,textvariable=self.tool,values=["Route","Surface brush","Barrier brush","Eraser"],state="readonly",width=15).pack(side="left");ttk.Combobox(brush,textvariable=self.paint,values=["asphalt","dirt","sand","grass"],state="readonly",width=12).pack(side="left")
  self.canvas=tk.Canvas(root,background='#20262b',width=1100,height=750);self.canvas.pack(fill='both',expand=True);ttk.Label(root,textvariable=self.status).pack(fill='x')
  self.canvas.bind('<Button-1>',self.press);self.canvas.bind('<B1-Motion>',self.motion);self.canvas.bind('<ButtonRelease-1>',self.release);self.canvas.bind('<Button-3>',self.delete);self.canvas.bind('<Configure>',lambda _:self.draw());self.sync();self.generate()
 def sync(self):
  self.name.set(self.spec['name']);self.ident.set(self.spec['id']);self.width.set(str(self.spec['road_width']));self.surface.set(self.spec['surface']);self.closed.set(self.spec['closed'])
 def remember(self):self.history.append(copy.deepcopy(self.spec));self.history=self.history[-50:];self.redo.clear()
 def undo(self):
  if self.history:self.redo.append(copy.deepcopy(self.spec));self.spec=self.history.pop();self.sync();self.generate()
 def redo_action(self):
  if self.redo:self.history.append(copy.deepcopy(self.spec));self.spec=self.redo.pop();self.sync();self.generate()
 def apply(self):
  try:
   w=float(self.width.get());self.remember();self.spec.update(id=self.ident.get(),name=self.name.get(),road_width=w,surface=self.surface.get(),closed=self.closed.get());self.spec.pop('road_texture',None);self.spec['modes']=['circuit','time_trial','drift','elimination'] if self.closed.get() else ['rally'];self.generate()
  except ValueError as e:self.status.set(str(e))
 def open(self):
  path=filedialog.askopenfilename(filetypes=[('JSON','*.json')]);
  if not path:return
  try:
   data=json.loads(Path(path).read_text());data=data.get('author_spec',data);build(data);self.remember();self.spec=data;self.sync();self.generate()
  except Exception as e:messagebox.showerror('Invalid spec',str(e))
 def save_spec(self):
  path=filedialog.asksaveasfilename(defaultextension='.json');
  if path:dump(Path(path),self.spec)
 def generate(self):
  try:self.track=build(self.spec);self.status.set(str(stats(self.track)))
  except (KeyError,ValueError,TypeError) as e:self.track=None;self.status.set('Draft: '+str(e))
  self.draw()
 def export(self):
  try:
   track=build(self.spec);dest=ROOT/'data/tracks'/f"{track['id']}.json";dump(dest,track);self.status.set('Exported '+str(dest)+'; regenerate registry before export.')
  except Exception as e:messagebox.showerror('Track invalid',str(e))
 def reverse(self):
  try:r=reverse(build(self.spec));self.remember();self.spec=r['author_spec'];self.sync();self.generate()
  except Exception as e:messagebox.showerror('Cannot reverse',str(e))
 def load_reference(self):
  p=filedialog.askopenfilename(filetypes=[('Image','*.png *.jpg *.jpeg *.webp')]);
  if not p:return
  try:
   with Image.open(p) as im:
    if im.width*im.height>16_000_000:raise ValueError('Reference too large')
    self.reference=im.convert('RGBA')
   self.draw()
  except Exception as e:messagebox.showerror('Reference',str(e))
 def clear_reference(self):self.reference=None;self.draw()
 def draw(self):
  self.canvas.delete('all');w,h=self.spec['size'];self.scale=min(max(1,self.canvas.winfo_width())/(w*16),max(1,self.canvas.winfo_height())/(h*16),1.0)
  W,H=int(w*16*self.scale),int(h*16*self.scale)
  if W<1 or H<1:return
  if self.track:
   try:
    texdir=ROOT/'assets/Wheels_in_pixels/Tilesets';g=Image.open(texdir/(self.track['ground_texture']+'.png')).convert('RGBA');r=Image.open(texdir/(self.track['road_texture']+'.png')).convert('RGBA');full=Image.new('RGBA',(w*16,h*16));tile=g.crop((144,32,160,48))
    for y in range(h):
     for x in range(w):full.paste(tile,(x*16,y*16))
    for x,y,ax,ay in self.track['tiles']:
     im=r.crop((ax*16,ay*16,ax*16+16,ay*16+16));full.alpha_composite(im,(x*16,y*16))
    if self.reference:
     ref=self.reference.resize(full.size,Image.Resampling.NEAREST);ref.putalpha(ref.getchannel('A').point(lambda a:int(a*.4)));full.alpha_composite(ref)
    self.preview_photo=ImageTk.PhotoImage(full.resize((W,H),Image.Resampling.NEAREST));self.canvas.create_image(0,0,anchor='nw',image=self.preview_photo)
   except OSError:self.status.set('Import assets for actual atlas preview; geometry still editable.')
   for gate in self.track['gates']:
    import math
    x,y=gate['p'];a=gate['heading'];d=gate['width']/2;self.canvas.create_line((x-math.sin(a)*d)*self.scale,(y+math.cos(a)*d)*self.scale,(x+math.sin(a)*d)*self.scale,(y-math.cos(a)*d)*self.scale,fill='#ffda67',width=2)
   for slot in self.track['grid']:
    x,y=[a*self.scale for a in slot['p']];self.canvas.create_rectangle(x-3,y-3,x+3,y+3,outline='#7dffab')
   for x,y,surface in self.track.get('paint_cells',[]):
    self.canvas.create_rectangle(x*16*self.scale,y*16*self.scale,(x+1)*16*self.scale,(y+1)*16*self.scale,outline={'asphalt':'#777777','dirt':'#c47e54','sand':'#e1b252','grass':'#43ad65'}[surface])
   for prop in self.track['props']:
    x,y=[a*self.scale for a in prop['p']];self.canvas.create_oval(x-2,y-2,x+2,y+2,fill='#28212a')
  pts=self.spec['points'];line=pts+[pts[0]] if self.spec['closed'] else pts
  if len(line)>1:self.canvas.create_line(*[a*self.scale for p in line for a in p],fill='#5ce9ff',width=2)
  for i,p in enumerate(pts):
   x,y=[a*self.scale for a in p];self.canvas.create_oval(x-5,y-5,x+5,y+5,fill='#ff9659' if i==0 else '#5ce9ff');self.canvas.create_text(x+8,y-8,text=str(i),fill='white')
 def nearest(self,x,y):
  return next((i for i,p in enumerate(self.spec['points']) if (p[0]*self.scale-x)**2+(p[1]*self.scale-y)**2<100),None)
 def press(self,e):
  self.remember();self.last_brush=None
  if self.tool.get()!="Route":self.brush(e);return
  self.drag=self.nearest(e.x,e.y)
  if self.drag is None:self.spec['points'].append([round(e.x/self.scale),round(e.y/self.scale)]);self.drag=len(self.spec['points'])-1
 def motion(self,e):
  if self.tool.get()!="Route":self.brush(e);return
  if self.drag is not None:self.spec['points'][self.drag]=[round(e.x/self.scale),round(e.y/self.scale)];self.track=None;self.draw()
 def release(self,e):self.drag=None;self.last_brush=None;self.generate()
 def brush(self,e):
  import math
  x,y=int(e.x/self.scale//16),int(e.y/self.scale//16);w,h=self.spec["size"]
  if not(0<=x<w and 0<=y<h):return
  current=(x,y);prev=self.last_brush or current;dx=x-prev[0];dy=y-prev[1];n=max(1,abs(dx),abs(dy));angle=math.atan2(dy,dx) if dx or dy else 0.0
  paints={(p[0],p[1]):p[2] for p in self.spec.get("paint_cells",[])};barriers={(int(p[0]//16),int(p[1]//16)):p for p in self.spec.get("barriers",[])}
  for i in range(n+1):
   q=(round(prev[0]+dx*i/n),round(prev[1]+dy*i/n))
   if self.tool.get()=="Surface brush":paints[q]=self.paint.get()
   elif self.tool.get()=="Barrier brush":barriers[q]=[q[0]*16+8,q[1]*16+8,angle]
   else:paints.pop(q,None);barriers.pop(q,None)
  self.spec["paint_cells"]=[[a,b,s] for (a,b),s in sorted(paints.items())];self.spec["barriers"]=list(barriers.values());self.last_brush=current
  self.canvas.create_rectangle(x*16*self.scale,y*16*self.scale,(x+1)*16*self.scale,(y+1)*16*self.scale,outline="#ffcc55",width=2)
 def delete(self,e):
  i=self.nearest(e.x,e.y)
  if i is not None and len(self.spec['points'])>2:self.remember();self.spec['points'].pop(i);self.generate()
if __name__=='__main__':
 root=tk.Tk();Studio(root);root.mainloop()
```

## `tools/setup.ps1`

```powershell
param([Parameter(Mandatory=$true)][string]$AssetZip, [Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
function Run-Checked([string]$Exe, [string[]]$Arguments) {
    & $Exe @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Failed ($LASTEXITCODE): $Exe $Arguments" }
}
Run-Checked 'python' @('-m','pip','install','-r','requirements.txt')
Run-Checked 'python' @('tools/import_assets.py',$AssetZip)
Run-Checked 'python' @('tools/build_tracks.py')
Run-Checked 'python' @('tools/build_lab.py')
Run-Checked 'python' @('tools/build_registry.py')
$env:RR_ASSET_ZIP = (Resolve-Path $AssetZip).Path
Run-Checked 'python' @('-m','unittest','discover','-s','tests','-p','test_tools.py','-v')
Run-Checked $Godot @('--version')
Run-Checked $Godot @('--headless','--path','.','--editor','--import')
Run-Checked $Godot @('--headless','--path','.','--script','res://tests/run_all.gd')
Write-Host 'Setup and tests passed. Start Godot with --path . or open project.godot.'
```

## `scripts/ai_driver.gd`

```gdscript
extends RefCounted
class_name RR_AIDriver
const RIVALS := [
 {"name":"Kenji Sato","skill":.88,"aggression":.68,"wet":.82,"consistency":.91,"reaction":.12,"defense":.55,"tire":.78,"vehicle":"Hachiroku_Drifter"},
 {"name":"Elena Rossi","skill":.95,"aggression":.56,"wet":.90,"consistency":.97,"reaction":.09,"defense":.83,"tire":.92,"vehicle":"Italian_Supercar_87"},
 {"name":"Marcus Vance","skill":.83,"aggression":.95,"wet":.72,"consistency":.72,"reaction":.15,"defense":.82,"tire":.50,"vehicle":"High_Wing_Muscle"},
 {"name":"Freya Lind","skill":.90,"aggression":.66,"wet":.98,"consistency":.90,"reaction":.11,"defense":.65,"tire":.86,"vehicle":"Group_B_Legend"},
 {"name":"Diego Morales","skill":.78,"aggression":.62,"wet":.86,"consistency":.84,"reaction":.18,"defense":.59,"tire":.80,"vehicle":"Modern_Monster_Pickup"},
 {"name":"Chloe Sterling","skill":.92,"aggression":.70,"wet":.91,"consistency":.93,"reaction":.10,"defense":.76,"tire":.88,"vehicle":"Stuttgart_91"},
 {"name":"Viktor Krol","skill":.91,"aggression":.83,"wet":.80,"consistency":.86,"reaction":.12,"defense":.78,"tire":.66,"vehicle":"Midnight_Godzilla"}]
var profile: Dictionary
var rng := RandomNumberGenerator.new()
var previous_s := -1.0
var stuck := 0.0
var recoveries := 0
var lane := 0.0
var think := 0.0
var last_error := 0.0
var cached := RR_VehicleModel.intent()
var target := Vector2.ZERO
var target_speed := 0.0
var reset_requested := false
var mode := "FOLLOW"

func _init(index: int = 0, seed_value: int = 1) -> void:
	profile=RIVALS[posmod(index,RIVALS.size())].duplicate(true)
	rng.seed=seed_value+index*137

func sample(car: RR_Vehicle, track: RR_Track, others: Array[RR_Vehicle], dt: float, difficulty: float) -> Dictionary:
	var speed := car.model.velocity.length()
	var proj := track.project(car.position,previous_s)
	if is_inf(float(proj.distance)):
		proj=track.project(car.position)
	previous_s=float(proj.s)
	var fwd := Vector2.from_angle(car.model.heading)
	var look := clampf(28+speed*3.5,32,120)
	var ahead := track.sample(previous_s+look)
	var further := track.sample(previous_s+look+75)
	var curvature := absf(wrapf(float(further.heading)-float(ahead.heading),-PI,PI))/15.0
	var wet := track.wetness
	var mu := RR_VehicleModel.surface_mu(track.surface_at(car.position),wet,float(car.model.stats.loose_grip))*float(car.model.stats.mu)
	var corner_speed := sqrt(mu*9.81/maxf(curvature,.002))
	target_speed=minf(float(car.model.stats.top),corner_speed)*float(profile.skill)*clampf(difficulty,.60,1.12)*lerpf(1.0,float(profile.wet),wet)
	target_speed*=lerpf(.72,1.0,car.model.tires)*lerpf(1.0,.92,float(profile.tire))
	think-=dt
	if think<=0:
		think=float(profile.reaction)
		last_error=rng.randf_range(-1,1)*(1.0-float(profile.consistency))*.28
		var desired := 0.0
		for other in others:
			if other==car or not other.enabled:
				continue
			var offset := other.position-car.position
			var longitudinal := offset.dot(fwd)
			var lateral := fwd.cross(offset)
			if longitudinal>0 and longitudinal<70 and absf(lateral)<22:
				var side := -1.0 if lateral>0 else 1.0
				desired=side*float(track.spec.width)*.22
				if float(profile.aggression)<.65:
					target_speed=minf(target_speed,other.model.velocity.length()+1.0)
				break
		lane=lerpf(lane,desired,.6)
	var tangent := Vector2.from_angle(float(ahead.heading))
	target=Vector2(ahead.p)+Vector2(-tangent.y,tangent.x)*lane
	var error := wrapf((target-car.position).angle()-car.model.heading,-PI,PI)
	var intent := RR_VehicleModel.intent()
	intent.steer=clampf(error*1.7+last_error,-1,1)
	intent.throttle=clampf((target_speed-speed)*.35,0,1)
	intent.brake=clampf((speed-target_speed)*.25,0,1)
	if absf(error)>.65:
		intent.throttle=minf(float(intent.throttle),.3)
		intent.brake=maxf(float(intent.brake),.32 if speed>10 else 0.0)
	intent.boost=absf(error)<.09 and curvature<.008 and speed>12 and float(profile.aggression)>.7
	stuck=stuck+dt if speed<1.0 or absf(error)>2.5 else maxf(0,stuck-dt*2)
	reset_requested=false
	mode="FOLLOW"
	if stuck>2.0:
		mode="RECOVER"
		intent.throttle=0.0
		intent.brake=1.0
		intent.steer=-signf(error)
	if stuck>5.0:
		reset_requested=true
		recoveries+=1
		stuck=0.0
		previous_s=-1.0
	cached=intent
	return intent
```

## `scripts/benchmarks.gd`

```gdscript
extends RefCounted
class_name RR_Benchmarks
## Uses the real simulation core, not a separate approximation. No collisions in the measurement rig.
const DT := 1.0/60.0
static func measure(spec: Dictionary, surface: String = "asphalt", wet: float = 0.0) -> Dictionary:
	var model := RR_VehicleModel.new(spec)
	var intent := RR_VehicleModel.intent()
	intent.throttle=1.0
	var zero_to_60: Variant=null
	var zero_to_100: Variant=null
	var distance:=0.0
	var peak:=0.0
	for i in range(60*45):
		distance+=model.step(intent,surface,surface,wet,DT).length()/RR_VehicleModel.PPM
		var kmh:=model.velocity.length()*3.6
		peak=maxf(peak,kmh)
		if zero_to_60==null and kmh>=60.0:
			zero_to_60=(i+1)*DT
		if zero_to_100==null and kmh>=100.0:
			zero_to_100=(i+1)*DT
	var braking:=RR_VehicleModel.new(spec)
	braking.velocity=Vector2(minf(100.0,peak)/3.6,0)
	var brake:=RR_VehicleModel.intent()
	brake.brake=1.0
	var stop_distance:=0.0
	var stop_time:=0.0
	for i in range(1200):
		stop_distance+=braking.step(brake,surface,surface,wet,DT).length()/RR_VehicleModel.PPM
		stop_time=(i+1)*DT
		if braking.velocity.length()<.35:
			break
	var turning:=RR_VehicleModel.new(spec)
	turning.velocity=Vector2(12,0)
	var corner:=RR_VehicleModel.intent()
	corner.steer=.45
	var max_lat:=0.0
	var p:=Vector2.ZERO
	for i in range(180):
		var u:=turning.velocity.length()
		corner.throttle=clampf((12-u)*.5,0,1)
		corner.brake=clampf((u-12)*.4,0,1)
		p+=turning.step(corner,surface,surface,wet,DT)
		max_lat=maxf(max_lat,absf(turning.yaw)*turning.velocity.length()/9.81)
	return {"zero_to_60_s":zero_to_60,"zero_to_100_s":zero_to_100,"peak_kmh":peak,"accel_distance_m":distance,"brake_distance_m":stop_distance,"brake_time_s":stop_time,"brake_from_kmh":minf(100.0,peak),"corner_g_proxy":max_lat,"end_corner_position":[p.x,p.y],"surface":surface,"wet":wet}

static func performance_rating(measurement: Dictionary) -> int:
	var acceleration:=clampf(1.0-float(measurement.zero_to_60_s if measurement.zero_to_60_s!=null else 30)/18.0,0,1)
	var speed:=clampf(float(measurement.peak_kmh)/250.0,0,1)
	var braking:=clampf(1.0-float(measurement.brake_distance_m)/100.0,0,1)*clampf(float(measurement.brake_from_kmh)/100.0,0,1)
	var corner:=clampf(float(measurement.corner_g_proxy)/1.6,0,1)
	return clampi(roundi(100+899*(acceleration*.30+speed*.32+braking*.18+corner*.20)),100,999)

static func class_name_for(rating: int) -> String:
	if rating>=820:return "S"
	if rating>=700:return "A"
	if rating>=580:return "B"
	if rating>=460:return "C"
	return "D"

static func all(catalog: RR_Catalog) -> Dictionary:
	var rows: Dictionary={}
	for id: String in catalog.ids():
		var spec: Dictionary=catalog.definition(id).stats
		var dry:=measure(spec)
		rows[id]={"dry":dry,"wet":measure(spec,"asphalt",1.0),"dirt":measure(spec,"dirt"),"measured_rating_candidate":performance_rating(dry),"authored_rating":spec.rating,"class":class_name_for(int(spec.rating))}
	return rows
```

## `scripts/career.gd`

```gdscript
extends RefCounted
class_name RR_Career
const PATH := "user://career_v1.json"
const STARTERS := ["Classic_Bug","Compact_Rally_Hatch","Tiny_British_Hot_Hatch"]
const POINTS := [25,18,15,12,10,8,6,4,2,1]
const BRANDS := {"super":"Apex Motorsport","rally":"Redline Competition","muscle":"Ironworks Classics","offroad":"Terra Utility","bike":"Velocity Moto","novelty":"Heritage Works"}
const PARTS := {
 "sport_engine":{"slot":"engine","price":1200,"mods":{"accel":1.12},"rating":45,"exclude":["electric"]},
 "turbo":{"slot":"turbo","price":2400,"mods":{"accel":1.18,"top":1.06},"rating":65,"exclude":["electric","bike"]},
 "race_tires":{"slot":"tires","price":1500,"mods":{"mu":1.12},"rating":40,"exclude":[]},
 "sport_suspension":{"slot":"suspension","price":1300,"mods":{"steer_deg":1.10},"rating":25,"exclude":[]},
 "weight_reduction":{"slot":"weight","price":1800,"mods":{"mass":.90,"accel":1.05},"rating":35,"exclude":[]},
 "nitro_kit":{"slot":"nitrous","price":1900,"mods":{"accel":1.03},"rating":20,"exclude":[]},
 "close_ratio":{"slot":"transmission","price":1600,"mods":{"final_drive":1.12},"rating":25,"exclude":["electric"]},
 "awd_conversion":{"slot":"drivetrain","price":3200,"mods":{"front_drive":.5},"rating":45,"exclude":["bike","electric"]}}
const EVENTS := [
 {"id":"club_cup","name":"Redline Club Cup","track":"redline_gp","mode":"circuit","class":"D","license":"","reward":1500,"laps":3},
 {"id":"midnight","name":"Midnight Sprint","track":"redline_gp_reverse","mode":"circuit","class":"B","license":"National_D","reward":4000,"laps":3},
 {"id":"endurance","name":"Redline Endurance GP","track":"redline_gp","mode":"circuit","class":"S","license":"Club_C","reward":9500,"laps":12},
 {"id":"spec_cup","name":"Spec Challenge","track":"redline_gp","mode":"circuit","class":"*","license":"","reward":900,"laps":3,"spec_race":true},
 {"id":"rally_cup","name":"Terra Rally Cup","track":"copper_rally","mode":"circuit","family":"rally","class":"*","license":"","reward":1600,"laps":3},
 {"id":"rival_kenji","name":"Kenji Rival Challenge","track":"redline_gp","mode":"circuit","class":"*","license":"","reward":1800,"laps":3,"rival":"Kenji Sato"}]
var catalog: RR_Catalog
var profile: Dictionary
var sandbox:=false
var last_error:=""

func _init(assets: RR_Catalog, isolated: bool = false) -> void:
	catalog=assets
	sandbox=isolated
	profile=fresh()

static func fresh() -> Dictionary:
	return {"schema":1,"credits":5000,"owned":{},"active":"","inventory":{},"ledger":{},"history":[],"licenses":{},"achievements":[],"championship":{},"completed_events":{},"rivals":{},"stats":{"wins":0,"races":0,"distance_m":0.0}}

func load_profile() -> bool:
	if sandbox:
		return true
	var loaded: Variant=RR_SaveStore.recover(PATH)
	if loaded==null:
		if FileAccess.file_exists(PATH) or FileAccess.file_exists(PATH+".bak"):
			last_error="Career save is corrupt; no overwrite performed."
			return false
		return true
	if not valid(loaded):
		last_error="Unsupported or invalid career save; preserve original."
		return false
	profile=loaded
	return true

func valid(value: Variant) -> bool:
	if not value is Dictionary or int(value.get("schema",0))!=1:
		return false
	if not (value.get("credits") is float or value.get("credits") is int) or float(value.credits)<0 or float(value.credits)>1e9:
		return false
	for key in ["owned","inventory","ledger","licenses","championship","stats","completed_events","rivals"]:
		if not value.get(key) is Dictionary:
			return false
	if not value.get("history") is Array or not value.get("achievements") is Array or value.history.size()>2000 or value.owned.size()>500:
		return false
	for id in value.owned:
		var v: Variant=value.owned[id]
		if not v is Dictionary or catalog.definition(str(v.get("vehicle",""))).is_empty() or not v.get("parts") is Dictionary or not v.get("tuning") is Dictionary or not v.get("presets") is Dictionary:
			return false
		for part in v.parts.values():
			if not PARTS.has(part):return false
	return str(value.get("active",""))=="" or value.owned.has(value.active)

func commit(next: Dictionary) -> bool:
	if not valid(next):
		last_error="Invalid career transaction."
		return false
	if not sandbox:
		var err:=RR_SaveStore.write(PATH,next)
		if err!=OK:
			last_error="Save failed: "+error_string(err)
			return false
	profile=next
	last_error=""
	return true

func new_instance(vehicle: String,livery: String,used: bool = false) -> Dictionary:
	return {"vehicle":vehicle,"livery":livery,"parts":{},"tuning":{"brake_bias":.62,"final_drive":1.0,"steering":1.0},"presets":{},"wins":0,"races":0,"distance_m":18000.0 if used else 0.0,"condition":.85 if used else 1.0}

func choose_starter(id: String) -> bool:
	if not profile.owned.is_empty() or not STARTERS.has(id):return false
	var n:=profile.duplicate(true)
	var instance:=Crypto.new().generate_random_bytes(16).hex_encode()
	n.owned[instance]=new_instance(id,"default")
	n.active=instance
	return commit(n)

func dealer(used: bool = false) -> Array:
	var rows:=[]
	for id: String in catalog.ids():
		var d:=catalog.definition(id)
		rows.append({"vehicle":id,"brand":BRANDS[d.family],"price":roundi(float(d.stats.price)*(.68 if used else 1.0)),"class":RR_Benchmarks.class_name_for(int(d.stats.rating)),"used":used,"thumbnail":d.get("thumbnail","")})
	return rows

func buy_vehicle(id: String,used: bool = false) -> bool:
	var d:=catalog.definition(id)
	if d.is_empty() or profile.owned.size()>=500:return false
	var price:=roundi(float(d.stats.price)*(.68 if used else 1.0))
	if float(profile.credits)<price:return false
	var n:=profile.duplicate(true)
	n.credits-=price
	var instance:=Crypto.new().generate_random_bytes(16).hex_encode()
	n.owned[instance]=new_instance(id,"default",used)
	n.active=instance
	if n.owned.size()>=10 and not n.achievements.has("growing_garage"):n.achievements.append("growing_garage")
	return commit(n)

func select_instance(id: String) -> bool:
	if not profile.owned.has(id):return false
	var n:=profile.duplicate(true)
	n.active=id
	return commit(n)

func compatible(id: String,part: String) -> bool:
	if not profile.owned.has(id) or not PARTS.has(part):return false
	var stats: Dictionary=catalog.definition(profile.owned[id].vehicle).stats
	for tag in PARTS[part].exclude:
		if stats.get(tag,false):return false
	return true

func buy_equip(id: String,part: String) -> bool:
	if not compatible(id,part):return false
	var n:=profile.duplicate(true)
	var item: Dictionary=PARTS[part]
	# Each owned car gets a separate purchased part inventory. Re-equipping is free.
	var key:=id+"_"+part
	if not n.inventory.has(key):
		if float(n.credits)<float(item.price):return false
		n.credits-=item.price
		n.inventory[key]=true
	n.owned[id].parts[item.slot]=part
	return commit(n)

func tune(id: String,values: Dictionary,preset: String = "") -> bool:
	if not profile.owned.has(id):return false
	var n:=profile.duplicate(true)
	var t: Dictionary=n.owned[id].tuning
	t.brake_bias=clampf(float(values.get("brake_bias",t.brake_bias)),.35,.75)
	t.final_drive=clampf(float(values.get("final_drive",t.final_drive)),.85,1.15)
	t.steering=clampf(float(values.get("steering",t.steering)),.75,1.25)
	if not preset.is_empty() and preset.length()<=40:n.owned[id].presets[preset]={"tuning":t.duplicate(true),"parts":n.owned[id].parts.duplicate(true)}
	return commit(n)

func apply_preset(id: String,preset: String) -> bool:
	if not profile.owned.has(id) or not profile.owned[id].presets.has(preset):return false
	var n:=profile.duplicate(true)
	var p: Dictionary=n.owned[id].presets[preset]
	for part in p.parts.values():
		if not n.inventory.has(id+"_"+str(part)) or not compatible(id,part):return false
	n.owned[id].parts=p.parts.duplicate(true)
	n.owned[id].tuning=p.tuning.duplicate(true)
	return commit(n)

func effective(id: String) -> Dictionary:
	if not profile.owned.has(id):return {}
	var v: Dictionary=profile.owned[id]
	var s: Dictionary=catalog.definition(v.vehicle).stats
	var slots: Array=v.parts.keys()
	slots.sort()
	var rating:=int(s.rating)
	for slot in slots:
		var p: Dictionary=PARTS[v.parts[slot]]
		for key in p.mods:
			if key=="front_drive":s[key]=p.mods[key]
			else:s[key]=float(s.get(key,1.0))*float(p.mods[key])
		rating+=int(p.rating)
	s.brake_bias=clampf(float(v.tuning.brake_bias),.35,.75)
	s.final_drive=float(s.get("final_drive",1.0))*clampf(float(v.tuning.final_drive),.85,1.15)
	s.steer_deg*=clampf(float(v.tuning.steering),.75,1.25)
	s.rating=clampi(rating,100,999)
	return s

func eligible(event: Dictionary,id: String) -> bool:
	var s:=effective(id)
	if s.is_empty():return false
	if not str(event.get("license","")).is_empty() and not profile.licenses.has(event.license):return false
	if event.get("class","*")!="*" and event["class"]!=RR_Benchmarks.class_name_for(int(s.rating)):return false
	return not event.has("family") or catalog.definition(profile.owned[id].vehicle).family==event.family

func grant_license(id: String,seconds: float,valid_run: bool) -> bool:
	if not valid_run:return false
	var limits: Dictionary={"National_D":[50.0,62.0,78.0],"Club_C":[45.0,55.0,68.0]}
	if not limits.has(id) or (id=="Club_C" and not profile.licenses.has("National_D")):return false
	var l: Array=limits[id]
	var medal:=3 if seconds<=l[0] else (2 if seconds<=l[1] else (1 if seconds<=l[2] else 0))
	if medal==0:return false
	var n:=profile.duplicate(true)
	n.licenses[id]=maxi(medal,int(n.licenses.get(id,0)))
	if not n.achievements.has("clean_sweep"):n.achievements.append("clean_sweep")
	return commit(n)

func settle(result: Dictionary,event: Dictionary,id: String) -> bool:
	var run:=str(result.get("run_id",""))
	if sandbox or result.get("context")!="career" or not RR_SaveStore.safe_id(run) or profile.ledger.has(run) or not eligible(event,id):return false
	if result.get("track")!=event.track or result.get("mode")!=event.mode:return false
	var rows: Array=result.get("rows",[])
	var player:=rows.filter(func(r: Dictionary)->bool:return r.player)
	if player.size()!=1:return false
	var row: Dictionary=player[0]
	if row.vehicle!=profile.owned[id].vehicle:return false
	var n:=profile.duplicate(true)
	var payout:=roundi(float(event.reward)*clampf(1.0-(int(row.place)-1)*.18,.12,1.0)) if row.status=="FINISHED" else 0
	n.credits+=payout
	n.ledger[run]=true
	n.stats.races+=1
	n.stats.distance_m+=float(row.distance_m)
	n.owned[id].races+=1
	n.owned[id].distance_m+=float(row.distance_m)
	if row.status=="FINISHED" and int(row.place)==1:
		n.stats.wins+=1
		n.owned[id].wins+=1
		n.completed_events[event.id]=int(n.completed_events.get(event.id,0))+1
		if not n.achievements.has("first_checkered_flag"):n.achievements.append("first_checkered_flag")
		if event.has("rival"):n.rivals[event.rival]=int(n.rivals.get(event.rival,0))+1
	if float(row.score)>=10000 and not n.achievements.has("sideways_legend"):n.achievements.append("sideways_legend")
	n.history.append({"run":run,"event":event.id,"vehicle":row.vehicle,"instance":id,"place":row.place,"time":row.time,"best":row.best,"payout":payout,"score":row.score})
	if n.history.size()>2000:n.history.pop_front()
	return commit(n)

func create_championship(name: String,rounds: Array,opponents: Array) -> bool:
	if rounds.is_empty() or rounds.size()>24 or opponents.is_empty() or opponents.size()>15 or name.is_empty():return false
	for r: Dictionary in rounds:
		if not RR_SaveStore.safe_id(str(r.get("track",""))) or int(r.get("laps",0))<1:return false
	var n:=profile.duplicate(true)
	n.championship={"name":name,"rounds":rounds.duplicate(true),"opponents":opponents.duplicate(true),"round":0,"points":{},"wins":{},"ledger":{}}
	return commit(n)

func championship_round(result: Dictionary) -> bool:
	var c: Dictionary=profile.championship
	var run:=str(result.get("run_id",""))
	if c.is_empty() or int(c.round)>=c.rounds.size() or c.ledger.has(run) or result.get("context")!="championship":return false
	if result.track!=c.rounds[int(c.round)].track:return false
	var n:=profile.duplicate(true)
	var ch: Dictionary=n.championship
	for r: Dictionary in result.rows:
		if r.status!="FINISHED":continue
		var key:=str(r.name)
		var place:=int(r.place)
		ch.points[key]=int(ch.points.get(key,0))+(int(POINTS[place-1]) if place<=POINTS.size() else 0)
		ch.wins[key]=int(ch.wins.get(key,0))+int(place==1)
	ch.round+=1
	ch.ledger[run]=true
	return commit(n)
```

## `scripts/catalog.gd`

```gdscript
extends RefCounted
class_name RR_Catalog

const PATH = "res://data/asset_catalog.json"
var data: Dictionary = {}
var textures: Dictionary = {}

func load_catalog() -> bool:
	var value: Variant = read_json(PATH)
	if not value is Dictionary or value.get("schema", 0) != 1:
		push_error("Run tools/import_assets.py against the supplied ZIP first.")
		return false
	data = value
	return true

static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func ids() -> Array:
	var keys: Array = data.get("vehicles", {}).keys()
	keys.sort()
	return keys

func definition(id: String) -> Dictionary:
	return data.get("vehicles", {}).get(id, {}).duplicate(true)

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		if not ResourceLoader.exists(path, "Texture2D"):
			push_error("Missing texture: " + path)
			return null
		textures[path] = load(path) as Texture2D
	return textures[path]

static func vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func verify_all() -> PackedStringArray:
	var errors := PackedStringArray()
	for id: String in ids():
		var d := definition(id)
		for l: Dictionary in d.liveries.values():
			var tex := texture(l.path)
			if tex == null or tex.get_width() != int(l.frame_size[0]) * 16 or tex.get_height() != int(l.frame_size[1]):
				errors.append(id + ": " + str(l.path))
	return errors
```

## `scripts/economy.gd`

```gdscript
extends RefCounted
class_name RR_Economy
## Isolated, synthetic economy scenarios. No changes to live profiles, no claim about actual AI finish rates.
static func simulate(assets: RR_Catalog,races: int = 50) -> Dictionary:
	var out:={}
	for place in [1,3,8]:
		var credits:=5000
		var event: Dictionary=RR_Career.EVENTS[0]
		var payout:=roundi(float(event.reward)*clampf(1.0-(place-1)*.18,.12,1.0))
		var affordable:Array=[]
		for id:String in assets.ids():
			var d:=assets.definition(id)
			var price:=int(d.stats.price)
			var needed:=maxi(0,ceili(float(price-credits)/float(payout)))
			if needed<=races:affordable.append({"vehicle":id,"races":needed,"price":price})
		out["finish_%d"%place]={"per_race":payout,"credits_after":credits+payout*races,"affordable":affordable}
	return out
```

## `scripts/input_router.gd`

```gdscript
extends RefCounted
class_name RR_InputRouter
## Per-device snapshots; keyboard belongs to player 1. Sample once per physics tick.
var devices: Array[int] = [-1]
var previous_shift: Dictionary = {}
var previous_reset: Dictionary = {}
var absolute_mode := false
var manual := false
var abs_enabled := true
var tcs_enabled := true

func assign(ids: Array[int]) -> bool:
	var seen := {}
	for id in ids:
		if seen.has(id) or (id>=0 and not Input.get_connected_joypads().has(id)):
			return false
		seen[id]=true
	devices=ids.duplicate()
	previous_shift.clear()
	previous_reset.clear()
	return true

func sample(slot: int) -> Dictionary:
	var result := RR_VehicleModel.intent()
	result.manual=manual
	result.abs=abs_enabled
	result.tcs=tcs_enabled
	result.reset=false
	if slot>=devices.size():
		return result
	var id := devices[slot]
	var up := false
	var down := false
	var reset := false
	if id<0:
		result.throttle=float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		result.brake=float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
		result.steer=float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		result.handbrake=Input.is_physical_key_pressed(KEY_SPACE)
		result.boost=Input.is_physical_key_pressed(KEY_SHIFT)
		up=Input.is_physical_key_pressed(KEY_E)
		down=Input.is_physical_key_pressed(KEY_Q)
		reset=Input.is_physical_key_pressed(KEY_R)
	elif Input.get_connected_joypads().has(id):
		result.throttle=clampf(Input.get_joy_axis(id,JOY_AXIS_TRIGGER_RIGHT),0,1)
		result.brake=clampf(Input.get_joy_axis(id,JOY_AXIS_TRIGGER_LEFT),0,1)
		var stick := Vector2(Input.get_joy_axis(id,JOY_AXIS_LEFT_X),Input.get_joy_axis(id,JOY_AXIS_LEFT_Y))
		if stick.length()>.18:
			result.steer=clampf(stick.x,-1,1)
			if absolute_mode:
				result.absolute=true
				result.angle=stick.angle()
		result.handbrake=Input.is_joy_button_pressed(id,JOY_BUTTON_A)
		result.boost=Input.is_joy_button_pressed(id,JOY_BUTTON_B)
		up=Input.is_joy_button_pressed(id,JOY_BUTTON_RIGHT_SHOULDER)
		down=Input.is_joy_button_pressed(id,JOY_BUTTON_LEFT_SHOULDER)
		reset=Input.is_joy_button_pressed(id,JOY_BUTTON_Y)
	var shift := int(up)-int(down)
	result.shift=shift if shift!=int(previous_shift.get(slot,0)) else 0
	previous_shift[slot]=shift
	result.reset=reset and not previous_reset.get(slot,false)
	previous_reset[slot]=reset
	return result
```

## `scripts/main.gd`

```gdscript
extends Control
## Development shell. All lab/race controls use the same runtime. Not the final game menus.
const TRACKS := ["redline_gp","redline_gp_reverse","copper_rally","copper_rally_reverse","desert_dunes","desert_dunes_reverse","ridge_stage","quarter_mile","vehicle_lab"]
const MODES := ["lab","circuit","time_trial","drift","drag","elimination","rally"]
var assets := RR_Catalog.new()
var career: RR_Career
var race: RR_RaceSession
var views: Array[SubViewport] = []
var cameras: Array[Camera2D] = []
var view_huds: Array[Label] = []
var panel: VBoxContainer
var screen: HBoxContainer
var status: Label
var telemetry: RichTextLabel
var car_pick: OptionButton
var livery_pick: OptionButton
var track_pick: OptionButton
var mode_pick: OptionButton
var second_device: OptionButton
var weather: HSlider
var night: CheckBox
var debug_toggle: CheckBox
var residual_toggle: CheckBox
var manual_toggle: CheckBox
var absolute_toggle: CheckBox
var quality: CheckBox
var station_pick: OptionButton
var stats_rows: VBoxContainer
var live_sliders: Dictionary = {}
var career_rows: VBoxContainer
var run_event: Dictionary = {}
var run_instance := ""
var selected_event: OptionButton
var garage_pick: OptionButton
var used_toggle: CheckBox
var part_pick: OptionButton
var preset_pick: OptionButton
var benchmark_button: Button
var replay_state: RR_Replay
var replay_slider: HSlider
var replay_target: OptionButton
var info_timer := 0.0
var hud_ms: Array[float] = []
var paused := false
var career_available := false
var championship_input: LineEdit

func _ready() -> void:
	var layout := HBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(330,0)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	panel=VBoxContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	screen=HBoxContainer.new()
	screen.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(screen)
	var heading:=Label.new()
	heading.text="RETRO REDLINE / LAB"
	heading.add_theme_font_size_override("font_size",22)
	panel.add_child(heading)
	status=Label.new()
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(status)
	if not assets.load_catalog():
		status.text="Asset catalog missing. Run the setup commands in README.md."
		return
	career=RR_Career.new(assets)
	career_available=career.load_profile()
	car_pick=option(panel,assets.ids())
	for i in range(car_pick.item_count):
		if car_pick.get_item_text(i)=="Hachiroku_Drifter":car_pick.select(i)
	livery_pick=option(panel,[])
	car_pick.item_selected.connect(func(_i:int): refresh_liveries())
	refresh_liveries()
	var registry: Variant=RR_Catalog.read_json("res://data/track_registry.json")
	var track_ids: Array=TRACKS.duplicate()
	if registry is Dictionary:
		track_ids=registry.tracks.map(func(r:Dictionary)->String:return str(r.id))
	track_pick=option(panel,track_ids)
	track_pick.select(maxi(0,track_ids.find("vehicle_lab")))
	mode_pick=option(panel,MODES)
	second_device=option(panel,["Solo"])
	refresh_devices()
	Input.joy_connection_changed.connect(func(_id:int,_connected:bool):refresh_devices())
	weather=slider(panel,"Wetness",0,1,.05,0)
	weather.value_changed.connect(func(v:float):
		if is_instance_valid(race):
			race.weather_target=v)
	night=check(panel,"Night",false)
	night.toggled.connect(func(v:bool):
		if is_instance_valid(race):
			race.day_mod.color=Color(.55,.62,.82) if v else Color.WHITE)
	debug_toggle=check(panel,"Debug routes / grip / AI",true)
	debug_toggle.toggled.connect(func(v:bool):apply_debug(v))
	residual_toggle=check(panel,"Residual sprite rotation",false)
	residual_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race):
			for_car_residual(v))
	manual_toggle=check(panel,"Manual transmission",false)
	manual_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race):
			race.router.manual=v)
	absolute_toggle=check(panel,"Absolute stick heading",false)
	absolute_toggle.toggled.connect(func(v:bool):
		if is_instance_valid(race):
			race.router.absolute_mode=v)
	quality=check(panel,"Camera smoothing",true)
	quality.toggled.connect(func(v:bool):
		for c in cameras:
			c.position_smoothing_enabled=v)
	button(panel,"Start lab / race",func():launch({}))
	button(panel,"Pause / resume",toggle_pause)
	station_pick=option(panel,["Acceleration straight","Braking straight","Skidpad","Slalom","Dirt","Sand","Grass"])
	button(panel,"Move to lab station",move_station)
	telemetry=RichTextLabel.new()
	telemetry.custom_minimum_size=Vector2(300,190)
	telemetry.fit_content=true
	panel.add_child(telemetry)
	stats_rows=VBoxContainer.new()
	panel.add_child(stats_rows)
	benchmark_button=button(panel,"Benchmark selected vehicle",benchmark)
	button(panel,"Save live tuning to user data",save_tune)
	button(panel,"Load saved live tuning",load_tune)
	replay_slider=slider(panel,"Replay seek",0,1,.01,0)
	replay_slider.value_changed.connect(func(v:float):
		if replay_state!=null:
			replay_state.seek(v))
	replay_target=option(panel,[])
	button(panel,"Replay / play-pause",toggle_replay)
	button(panel,"Replay speed 0.5 / 1 / 2",cycle_replay_speed)
	button(panel,"Save replay & best lap ghost",save_replay)
	button(panel,"Load saved compatible ghost",load_ghost)
	career_rows=VBoxContainer.new()
	panel.add_child(career_rows)
	build_career()
	launch({})

func option(parent: VBoxContainer,values: Array) -> OptionButton:
	var o:=OptionButton.new()
	o.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for v in values:o.add_item(str(v))
	parent.add_child(o)
	return o

func button(parent: VBoxContainer,label: String,cb: Callable) -> Button:
	var b:=Button.new()
	b.text=label
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func check(parent: VBoxContainer,label: String,value: bool) -> CheckBox:
	var c:=CheckBox.new()
	c.text=label
	c.button_pressed=value
	parent.add_child(c)
	return c

func slider(parent: VBoxContainer,label: String,low: float,high: float,step: float,value: float) -> HSlider:
	var l:=Label.new()
	l.text=label+"  %.2f"%value
	parent.add_child(l)
	var s:=HSlider.new()
	s.min_value=low
	s.max_value=high
	s.step=step
	s.value=value
	s.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v:float):l.text=label+"  %.2f"%v)
	parent.add_child(s)
	return s

func selected(o: OptionButton) -> String:
	return o.get_item_text(o.selected) if o.selected>=0 else ""

func refresh_liveries() -> void:
	livery_pick.clear()
	var d:=assets.definition(selected(car_pick))
	var keys: Array=d.liveries.keys()
	keys.sort()
	for k in keys:livery_pick.add_item(str(k))
	livery_pick.select(keys.find("default"))

func refresh_devices() -> void:
	var old:=second_device.get_selected_id() if second_device.selected>=0 else -2
	second_device.clear()
	second_device.add_item("Solo keyboard",0)
	for d in Input.get_connected_joypads():second_device.add_item("Keyboard + pad %d"%d,d+1)
	var index:=second_device.get_item_index(old)
	second_device.select(maxi(0,index))
	if is_instance_valid(race) and race.player_count==2 and not Input.get_connected_joypads().has(race.router.devices[1]):
		race.paused=true
		status.text="Controller disconnected. Reconnect and resume, or start a new session."

func clear_world() -> void:
	replay_state=null
	ghost_data=null
	ghost_sprite=null
	if is_instance_valid(race):
		race.set_physics_process(false)
		race.get_parent().remove_child(race)
		race.queue_free()
	race=null
	for c in screen.get_children():
		screen.remove_child(c)
		c.queue_free()
	views.clear()
	cameras.clear()
	view_huds.clear()

func launch(extra: Dictionary) -> void:
	var track_id:=str(extra.get("track",selected(track_pick)))
	var mode:=str(extra.get("mode",selected(mode_pick)))
	if mode=="lab":track_id="vehicle_lab"
	var data: Variant=RR_Catalog.read_json("res://data/tracks/"+track_id+".json")
	if not data is Dictionary:
		status.text="Track data missing. Run tools/build_tracks.py."
		return
	if mode!="lab" and not data.modes.has(mode):
		status.text="Selected course does not support this mode."
		return
	clear_world()
	var pad:=second_device.get_selected_id()-1
	var players:=2 if pad>=0 and mode!="time_trial" and extra.get("context","quick")=="quick" else 1
	var world:=World2D.new()
	for i in range(players):
		var col:=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.size_flags_vertical=Control.SIZE_EXPAND_FILL
		screen.add_child(col)
		var hud:=Label.new()
		col.add_child(hud)
		view_huds.append(hud)
		var container:=SubViewportContainer.new()
		container.stretch=true
		container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		container.size_flags_vertical=Control.SIZE_EXPAND_FILL
		col.add_child(container)
		var vp:=SubViewport.new()
		vp.size=Vector2i(640,480)
		vp.world_2d=world
		vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		container.add_child(vp)
		views.append(vp)
		var camera:=Camera2D.new()
		camera.zoom=Vector2.ONE*(2.0 if players==1 else 1.4)
		camera.position_smoothing_enabled=quality.button_pressed
		camera.position_smoothing_speed=8.0
		vp.add_child(camera)
		camera.make_current()
		cameras.append(camera)
	race=RR_RaceSession.new()
	views[0].add_child(race)
	var cfg: Dictionary={"mode":mode,"players":players,"devices":[-1,pad] if players==2 else [-1],"vehicle_ids":[selected(car_pick)],"liveries":[selected(livery_pick)],"wetness":weather.value,"night":night.button_pressed,"max_time":90 if mode=="drift" else 360,"context":"quick"}
	cfg.merge(extra,true)
	if not race.setup(assets,data,cfg):
		status.text="Race setup failed. Check asset import, track and configuration."
		clear_world()
		return
	race.router.manual=manual_toggle.button_pressed
	race.router.absolute_mode=absolute_toggle.button_pressed
	race.completed.connect(on_result)
	apply_debug(debug_toggle.button_pressed)
	for_car_residual(residual_toggle.button_pressed)
	for i in range(cameras.size()):
		cameras[i].position=race.camera_targets[i].position
		cameras[i].reset_smoothing()
	paused=false
	ghost_data=null
	run_event=extra.get("event",{})
	run_instance=str(extra.get("instance",""))
	refresh_tuning()
	replay_target.clear()
	for v in race.vehicles:replay_target.add_item(v.id)
	status.text="WASD/arrows drive, Space drift, Shift boost, R reset, Q/E shift. Select a lab station or start a race."

func apply_debug(v: bool) -> void:
	if not is_instance_valid(race):return
	race.debug=v
	race.track.set_debug(v)
	race.queue_redraw()
	for car in race.vehicles:
		car.debug=v
		car.queue_redraw()

func for_car_residual(v: bool) -> void:
	for car in race.vehicles:car.residual=v

func refresh_tuning() -> void:
	for c in stats_rows.get_children():
		stats_rows.remove_child(c)
		c.queue_free()
	live_sliders.clear()
	var car:=race.vehicles[0]
	var specs: Dictionary={"mass":[100,3500,10],"accel":[2,18,.1],"brake":[3,20,.1],"mu":[.5,1.8,.01],"front_weight":[.35,.75,.01],"front_drive":[0,1,.05],"steer_deg":[18,50,1],"brake_bias":[.35,.75,.01],"final_drive":[.85,1.15,.01]}
	for k in specs:
		var lim: Array=specs[k]
		var value:=float(car.model.stats.get(k,.62 if k=="brake_bias" else 1.0))
		var s:=slider(stats_rows,str(k),lim[0],lim[1],lim[2],value)
		live_sliders[k]=s
		s.editable=race.mode=="lab"
		s.value_changed.connect(func(v:float):
			if is_instance_valid(race) and race.mode=="lab":
				race.vehicles[0].model.stats[k]=v)

func move_station() -> void:
	if not is_instance_valid(race) or race.mode!="lab":return
	var station: Dictionary=race.track.spec.stations[station_pick.selected]
	race.vehicles[0].spawn(RR_Catalog.vec(station.p),float(station.heading))
	cameras[0].reset_smoothing()

func toggle_pause() -> void:
	if is_instance_valid(race):
		if race.player_count==2 and not Input.get_connected_joypads().has(race.router.devices[1]):return
		race.paused=not race.paused
		paused=race.paused
		status.text="Paused" if paused else "Running"

func benchmark() -> void:
	var s: Dictionary=assets.definition(selected(car_pick)).stats
	if is_instance_valid(race) and race.mode=="lab":s=race.vehicles[0].model.stats
	var m:=RR_Benchmarks.measure(s,"asphalt",weather.value)
	status.text="Benchmark: 0–60 %s s, 0–100 %s s, peak %.1f km/h, stop %.1f m, measured PR candidate %d."%[str(m.zero_to_60_s),str(m.zero_to_100_s),m.peak_kmh,m.brake_distance_m,RR_Benchmarks.performance_rating(m)]

func save_tune() -> void:
	if not is_instance_valid(race) or race.mode!="lab":return
	var car:=race.vehicles[0]
	var values: Dictionary={}
	for k in live_sliders:values[k]=car.model.stats[k] if car.model.stats.has(k) else live_sliders[k].value
	var e:=RR_SaveStore.write("user://lab_tunes/"+car.definition.id+".json",{"schema":1,"values":values})
	status.text="Tune saved" if e==OK else error_string(e)

func load_tune() -> void:
	if not is_instance_valid(race) or race.mode!="lab":return
	var data: Variant=RR_SaveStore.recover("user://lab_tunes/"+race.vehicles[0].definition.id+".json")
	if not data is Dictionary or int(data.get("schema",0))!=1:return
	for k in live_sliders:
		if data.values.has(k):live_sliders[k].value=clampf(float(data.values[k]),live_sliders[k].min_value,live_sliders[k].max_value)

func on_result(result: Dictionary) -> void:
	var lines: Array[String]=[]
	for row: Dictionary in result.rows:lines.append("%d. %s — %s"%[row.place,row.name,row.status])
	status.text="Results\n"+"\n".join(lines)
	if career_available and not run_event.is_empty() and not run_instance.is_empty():
		if not career.settle(result,run_event,run_instance):status.text+="\nCareer transaction rejected: "+career.last_error
		refresh_garage()
	if career_available and result.context=="license":
		var row: Dictionary=result.rows[0]
		var granted:=career.grant_license(str(race.run_config.get("license","")),float(row.best) if row.best!=null else INF,row.best!=null and int(row.resets)==0 and row.status=="FINISHED")
		status.text+="\nLicense awarded" if granted else "\nLicense target not met"
	if career_available and result.context=="championship":
		career.championship_round(result)
		refresh_garage()

func toggle_replay() -> void:
	if not is_instance_valid(race) or race.state!="RESULTS" or race.replay.is_empty():return
	if replay_state==null:
		replay_state=RR_Replay.new(race.replay)
		replay_slider.max_value=replay_state.duration()
		for car in race.vehicles:
			car.enabled=false
			car.collision_layer=0
			car.collision_mask=0
	replay_state.playing=not replay_state.playing

func cycle_replay_speed() -> void:
	if replay_state!=null:replay_state.rate=1.0 if replay_state.rate==.5 else (2.0 if replay_state.rate==1.0 else .5)

func save_replay() -> void:
	if not is_instance_valid(race) or race.state!="RESULTS":return
	var e:=RR_SaveStore.write("user://replays/"+race.run_id+".json",{"schema":1,"result":race.result,"samples":race.replay})
	var best: Dictionary={}
	for lap: Dictionary in race.lap_events:
		if lap.id==race.vehicles[0].id and (best.is_empty() or lap.seconds<best.seconds):best=lap
	if not best.is_empty():
		var key:=ghost_key()
		var path:="user://ghosts/"+key+".json"
		var old: Variant=RR_SaveStore.recover(path)
		if not old is Dictionary or float(old.get("seconds",INF))>float(best.seconds):
			var g:=RR_Replay.extract_ghost(race.replay,best.id,best.start,best.finish)
			if g.size()>1:
				var ge:=RR_SaveStore.write(path,{"schema":1,"seconds":best.seconds,"samples":g,"vehicle":race.vehicles[0].definition.id})
				if ge!=OK:e=ge
	status.text="Replay/eligible ghost saved" if e==OK else error_string(e)

func ghost_key() -> String:
	var s:=JSON.stringify(race.vehicles[0].model.stats,"",true,true)
	return (str(race.track.spec.revision)+"_"+RR_RaceSession.PHYSICS_REV+"_"+race.mode+"_"+str(race.track.wetness)+"_"+s.sha256_text().substr(0,12)).sha256_text()

var ghost_data: RR_Replay
var ghost_sprite: Sprite2D
func load_ghost() -> void:
	if not is_instance_valid(race) or race.mode!="time_trial":return
	var data: Variant=RR_SaveStore.recover("user://ghosts/"+ghost_key()+".json")
	if not data is Dictionary or not data.get("samples") is Array or data.samples.size()<2:
		status.text="No matching ghost for this build, track, rules and weather."
		return
	if is_instance_valid(ghost_sprite):ghost_sprite.queue_free()
	ghost_data=RR_Replay.new(data.samples)
	ghost_sprite=Sprite2D.new()
	ghost_sprite.texture=race.vehicles[0].sprite.texture.duplicate()
	ghost_sprite.modulate=Color(.5,1,1,.45)
	ghost_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	race.add_child(ghost_sprite)

func _process(dt: float) -> void:
	if not is_instance_valid(race):return
	if replay_state!=null:
		replay_state.advance(dt)
		replay_slider.set_value_no_signal(replay_state.time)
		var poses:=replay_state.poses()
		for car in race.vehicles:
			if poses.has(car.id):
				var p: Dictionary=poses[car.id]
				car.position=p.p
				car.model.heading=p.angle
				car.rotation=p.angle
				car.visible=p.visible
				car.refresh_art()
	if ghost_data!=null and is_instance_valid(ghost_sprite):
		var p: Dictionary=race.progress[race.vehicles[0].id]
		var t:=race.timer-float(p.lap_start)
		ghost_sprite.visible=p.started and t<=ghost_data.duration()
		if ghost_sprite.visible:
			ghost_data.seek(t)
			var pose: Dictionary=ghost_data.poses().values()[0]
			ghost_sprite.position=pose.p
			var l: Dictionary=race.vehicles[0].livery
			var step:=TAU/16.0*float(l.step_sign)
			var i:=posmod(roundi(wrapf(float(pose.angle)-deg_to_rad(float(l.zero_deg)),-PI,PI)/step),16)
			(ghost_sprite.texture as AtlasTexture).region=Rect2(i*int(l.frame_size[0]),0,int(l.frame_size[0]),int(l.frame_size[1]))
	for i in range(cameras.size()):
		var car:=race.camera_targets[i]
		if replay_state!=null and replay_target.selected>=0:car=race.vehicles[replay_target.selected]
		cameras[i].position=car.position+car.model.velocity*1.8
		var p: Dictionary=race.progress[car.id]
		view_huds[i].text="%s  %.0f km/h  G%d   LAP %d/%d   %.1fs  %s"%[p.name,car.model.velocity.length()*3.6,car.model.gear,p.laps,race.target_laps,race.timer,race.state]
	hud_ms.append(dt*1000.0)
	if hud_ms.size()>240:hud_ms.pop_front()
	info_timer+=dt
	if info_timer>.25:
		info_timer=0
		var t:=race.vehicles[0].model.telemetry
		if not t.is_empty():
			var frames:=hud_ms.duplicate()
			frames.sort()
			telemetry.text="%s | %.0f FPS | p95 %.1f ms\nSpeed %.1f km/h | RPM %.0f | gear %d\nFront/rear load %.0f / %.0f N\nSlip %.2f / %.2f rad | grip %.2f / %.2f\nTires %.0f%% | boost %.0f%% | health %.0f%%\nImpacts %d | distance %.0f m\nDraw calls %s | Memory %.1f MB"%[t.surface,Engine.get_frames_per_second(),frames[int((frames.size()-1)*.95)],t.speed_kmh,t.rpm,t.gear,t.front_load,t.rear_load,t.front_slip,t.rear_slip,t.front_mu,t.rear_mu,t.tires*100,t.boost,t.health*100,race.vehicles[0].impacts,race.vehicles[0].odometer_m,str(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0]

func build_career() -> void:
	var title:=Label.new()
	title.text="CAREER DEVELOPMENT PANEL"
	career_rows.add_child(title)
	if not career_available:
		title.text=career.last_error
		return
	button(career_rows,"Choose selected starter",choose_starter)
	used_toggle=check(career_rows,"Used dealership (68% price)",false)
	button(career_rows,"Buy selected vehicle",buy_selected)
	garage_pick=option(career_rows,[])
	garage_pick.item_selected.connect(func(i:int):
		career.select_instance(str(garage_pick.get_item_metadata(i)))
		refresh_garage())
	part_pick=option(career_rows,RR_Career.PARTS.keys())
	button(career_rows,"Purchase / equip part",buy_part)
	preset_pick=option(career_rows,["Circuit","Rally","Drift","Drag"])
	button(career_rows,"Save tuning preset",save_preset)
	button(career_rows,"Apply tuning preset",apply_preset)
	selected_event=option(career_rows,RR_Career.EVENTS.map(func(e:Dictionary)->String:return e.name))
	button(career_rows,"Enter career event",enter_event)
	button(career_rows,"National D license test",func():enter_license("National_D"))
	button(career_rows,"Club C license test",func():enter_license("Club_C"))
	button(career_rows,"Show dealership price / brand",show_dealer)
	button(career_rows,"Simulate progression economy",simulate_economy)
	championship_input=LineEdit.new()
	championship_input.placeholder_text="Comma-separated closed track IDs"
	championship_input.text="redline_gp,copper_rally,desert_dunes"
	career_rows.add_child(championship_input)
	button(career_rows,"Create custom championship",create_championship)
	button(career_rows,"Continue championship",enter_championship)
	button(career_rows,"Show race history / mastery",show_history)
	button(career_rows,"Compare selected / active vehicle",compare_vehicles)
	refresh_garage()

func refresh_garage() -> void:
	if garage_pick==null:return
	garage_pick.clear()
	for id in career.profile.owned:
		var d: Dictionary=career.profile.owned[id]
		var s:=career.effective(id)
		garage_pick.add_item("%s [%s] %d wins"%[d.vehicle,RR_Benchmarks.class_name_for(int(s.rating)),d.wins])
		var i:=garage_pick.item_count-1
		garage_pick.set_item_metadata(i,id)
		if id==career.profile.active:garage_pick.select(i)
	status.text="Credits %d | Owned %d | Wins %d"%[career.profile.credits,career.profile.owned.size(),career.profile.stats.wins]

func enter_event() -> void:
	var event: Dictionary=RR_Career.EVENTS[selected_event.selected]
	var id:=str(career.profile.active)
	if not career.eligible(event,id):
		status.text="Not eligible: class, license or family requirement."
		return
	var d: Dictionary=career.profile.owned[id]
	launch({"context":"career","event":event,"instance":id,"track":event.track,"mode":event.mode,"laps":event.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(id)],"spec_race":event.get("spec_race",false),"eligible_vehicles":eligible_rivals(event),"condition":d.condition,"opponents":[event.rival] if event.has("rival") else [],"count":2 if event.has("rival") else 8,"max_time":900 if event.laps>6 else 360})

func create_championship() -> void:
	var rounds: Array=[]
	for key in championship_input.text.split(",",false):
		var track_id:=key.strip_edges()
		if not RR_SaveStore.safe_id(track_id):status.text="Invalid track ID";return
		var d: Variant=RR_Catalog.read_json("res://data/tracks/"+track_id+".json")
		if not d is Dictionary or not d.get("modes",[]).has("circuit"):status.text="Track is not circuit compatible: "+track_id;return
		rounds.append({"track":track_id,"laps":3})
	if career.create_championship("Custom cup",rounds,RR_AIDriver.RIVALS.map(func(r:Dictionary)->String:return r.name)):
		refresh_garage()
	else:status.text="Invalid championship configuration"

func enter_championship() -> void:
	var c: Dictionary=career.profile.championship
	if c.is_empty() or int(c.round)>=c.rounds.size() or not career.profile.owned.has(career.profile.active):
		status.text="No pending championship round or no vehicle."
		return
	var r: Dictionary=c.rounds[int(c.round)]
	var d: Dictionary=career.profile.owned[career.profile.active]
	launch({"context":"championship","track":r.track,"mode":"circuit","laps":r.laps,"vehicle_ids":[d.vehicle],"liveries":[d.livery],"builds":[career.effective(career.profile.active)],"opponents":c.opponents,"count":mini(8,c.opponents.size()+1)})

func show_history() -> void:
	var lines: Array[String]=[]
	for r: Dictionary in career.profile.history.slice(maxi(0,career.profile.history.size()-10)):
		lines.append("%s | %s | P%d | +%d"%[r.event,r.vehicle,r.place,r.payout])
	status.text="Recent races\n"+"\n".join(lines)+"\nMastery: "+JSON.stringify(career.profile.owned.get(career.profile.active,{}))+"\nChampionship: "+JSON.stringify(career.profile.championship.get("points",{}))

func compare_vehicles() -> void:
	var a:=RR_Benchmarks.measure(assets.definition(selected(car_pick)).stats)
	var b:=career.effective(career.profile.active)
	if b.is_empty():return
	var m:=RR_Benchmarks.measure(b)
	status.text="Selected %.1f km/h / stop %.1f m\nActive %.1f km/h / stop %.1f m"%[a.peak_kmh,a.brake_distance_m,m.peak_kmh,m.brake_distance_m]

func choose_starter() -> void:
	if career.choose_starter(selected(car_pick)):
		refresh_garage()
	else:
		status.text="Starter unavailable or already selected."

func buy_selected() -> void:
	if career.buy_vehicle(selected(car_pick),used_toggle.button_pressed):
		refresh_garage()
	else:
		status.text="Vehicle purchase rejected. Check funds."

func buy_part() -> void:
	if career.buy_equip(career.profile.active,selected(part_pick)):
		refresh_garage()
	else:
		status.text="Part incompatible or insufficient funds."

func save_preset() -> void:
	var values: Dictionary={"brake_bias":live_sliders.get("brake_bias").value if live_sliders.has("brake_bias") else .62,"final_drive":live_sliders.get("final_drive").value if live_sliders.has("final_drive") else 1.0}
	if career.tune(career.profile.active,values,selected(preset_pick)):
		refresh_garage()

func apply_preset() -> void:
	if career.apply_preset(career.profile.active,selected(preset_pick)):
		refresh_garage()

func enter_license(id: String) -> void:
	if id=="Club_C" and not career.profile.licenses.has("National_D"):
		status.text="National D required."
		return
	var vid: String="Compact_Rally_Hatch" if id=="National_D" else "Hachiroku_Drifter"
	launch({"context":"license","license":id,"track":"redline_gp","mode":"time_trial","laps":1,"vehicle_ids":[vid],"liveries":["default"],"wetness":0.0,"max_time":180})

func eligible_rivals(event: Dictionary) -> Array:
	var out:=[]
	for id: String in assets.ids():
		var d:=assets.definition(id)
		if event.get("class","*")!="*" and RR_Benchmarks.class_name_for(int(d.stats.rating))!=event["class"]:continue
		if event.has("family") and d.family!=event.family:continue
		out.append(id)
	return out

func show_dealer() -> void:
	var id:=selected(car_pick)
	for item: Dictionary in career.dealer(used_toggle.button_pressed):
		if item.vehicle==id:status.text="%s | %s | %d credits | class %s"%[item.brand,item.vehicle,item.price,item["class"]]

func simulate_economy() -> void:
	var report:=RR_Economy.simulate(assets,50)
	status.text=JSON.stringify(report,"  ")
```

## `scripts/race_fx.gd`

```gdscript
extends Node2D
class_name RR_RaceFX
## Bounded, world-space procedural marks and dust; no guessed animation frame order.
const MAX_MARKS := 1800
const MAX_DUST := 180
var marks: Array = []
var particles: Array = []
var last: Dictionary = {}
var enabled := true
var accumulator := 0.0

func update_effects(cars: Array[RR_Vehicle],dt: float) -> void:
	if not enabled:
		return
	for i in range(particles.size()-1,-1,-1):
		var p: Dictionary=particles[i]
		p.life-=dt
		p.p+=Vector2(p.v)*dt
		if p.life<=0:particles.remove_at(i)
	for car in cars:
		if not car.enabled or car.model.telemetry.is_empty():continue
		var telem: Dictionary=car.model.telemetry
		var f:=Vector2.from_angle(car.model.heading)
		var rear:=car.position-f*float(car.model.stats.wheelbase)*RR_VehicleModel.PPM*.45
		var skid:=absf(float(telem.rear_slip))>.18 and car.model.velocity.length()>5.0
		if skid:
			var right:=Vector2(-f.y,f.x)*float(car.definition.size_px[1])*.32
			for i in range(1 if car.model.stats.bike else 2):
				var pos:=rear+right*(-1 if i==0 else 1) if not car.model.stats.bike else rear
				var key:=car.id+str(i)
				if last.has(key) and Vector2(last[key]).distance_to(pos)<25.0 and Vector2(last[key]).distance_to(pos)>1.5:
					marks.append({"a":last[key],"b":pos,"color":Color(.12,.10,.13,.43)})
				last[key]=pos
			if particles.size()<MAX_DUST and Engine.get_physics_frames()%4==0:
				var color:=Color(.73,.76,.78,.34) if telem.surface=="asphalt" else Color(.69,.47,.30,.38)
				particles.append({"p":rear,"v":-f*10,"life":.55,"color":color})
		else:
			last.erase(car.id+"0")
			last.erase(car.id+"1")
	while marks.size()>MAX_MARKS:marks.pop_front()
	queue_redraw()

func _draw() -> void:
	if not enabled:return
	for m: Dictionary in marks:draw_line(m.a,m.b,m.color,1.5)
	for p: Dictionary in particles:
		var c: Color=p.color
		c.a*=float(p.life)/.55
		draw_circle(p.p,3+(1-float(p.life)/.55)*8,c)
```

## `scripts/race_session.gd`

```gdscript
extends Node2D
class_name RR_RaceSession
signal completed(result: Dictionary)
const PHYSICS_REV := "axle-1"
var catalog: RR_Catalog
var track: RR_Track
var vehicles: Array[RR_Vehicle] = []
var drivers: Dictionary = {}
var progress: Dictionary = {}
var router := RR_InputRouter.new()
var state := "GRID"
var mode := "circuit"
var target_laps := 3
var timer := 0.0
var countdown := 3.0
var finish_grace := 0.0
var finish_order: Array[String] = []
var run_id := ""
var seed_value := 1
var difficulty := 1.0
var player_count := 1
var paused := false
var max_time := 300.0
var next_elimination := 25.0
var replay: Array = []
var sample_accum := 0.0
var record_replay := true
var result: Dictionary = {}
var lap_events: Array = []
var day_mod := CanvasModulate.new()
var session_context := "quick"
var weather_target := 0.0
var camera_targets: Array[RR_Vehicle] = []
var debug := false
var effects: RR_RaceFX
var run_config: Dictionary
var pit_cooldowns: Dictionary = {}

func setup(assets: RR_Catalog, track_data: Dictionary, config: Dictionary) -> bool:
	catalog=assets
	run_config=config.duplicate(true)
	mode=str(config.get("mode","circuit"))
	if mode!="lab" and not track_data.get("modes",[]).has(mode):
		return false
	target_laps=clampi(int(config.get("laps",3)),1,99)
	seed_value=int(config.get("seed",1))
	difficulty=clampf(float(config.get("difficulty",1)),.6,1.12)
	max_time=clampf(float(config.get("max_time",300)),15,3600)
	player_count=clampi(int(config.get("players",1)),0,2)
	session_context=str(config.get("context","quick"))
	run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	track=RR_Track.new()
	add_child(track)
	if not track.setup(track_data,catalog):
		return false
	weather_target=clampf(float(config.get("wetness",0)),0,1)
	track.wetness=weather_target
	track.update_weather()
	effects=RR_RaceFX.new()
	effects.z_index=-1
	add_child(effects)
	day_mod.color=Color(0.55,0.62,0.82) if config.get("night",false) else Color.WHITE
	add_child(day_mod)
	var selected: Array = config.get("vehicle_ids",["Hachiroku_Drifter"])
	var liveries: Array = config.get("liveries",["default"])
	var count := clampi(int(config.get("count",8)),maxi(player_count,1),track_data.grid.size())
	if mode in ["lab","time_trial"]:
		count=1
	if mode=="lab":
		count=maxi(player_count,1)
	var ids: Array[int] = []
	for d in config.get("devices",[-1]):
		ids.append(int(d))
	if player_count>0 and (ids.size()<player_count or not router.assign(ids)):
		return false
	for i in range(count):
		var ai := RR_AIDriver.new(i-player_count,seed_value)
		var player := i<player_count
		var vid := str(selected[mini(i,selected.size()-1)]) if player or config.get("spec_race",false) else str(ai.profile.vehicle)
		if not player and config.has("opponents") and not config.opponents.is_empty():
			var wanted: String=str(config.opponents[(i-player_count)%config.opponents.size()])
			for rival: Dictionary in RR_AIDriver.RIVALS:
				if rival.name==wanted:
					ai.profile=rival.duplicate(true)
					if not config.get("spec_race",false):vid=str(rival.vehicle)
					break
		if not player and config.has("eligible_vehicles") and not config.eligible_vehicles.is_empty() and not config.eligible_vehicles.has(vid):
			vid=str(config.eligible_vehicles[(i-player_count)%config.eligible_vehicles.size()])
		var definition := catalog.definition(vid)
		if definition.is_empty():
			return false
		if config.has("builds") and ((player and config.builds.size()>i) or config.get("spec_race",false)):
			definition.stats=config.builds[mini(i,config.builds.size()-1)].duplicate(true)
		var chosen := str(liveries[mini(i,liveries.size()-1)]) if player else "default"
		var v := RR_Vehicle.new()
		if not v.setup(definition,chosen,catalog,track,"racer_%02d"%i):
			v.free()
			return false
		add_child(v)
		vehicles.append(v)
		var slot: Dictionary = track_data.grid[i]
		v.spawn(RR_Catalog.vec(slot.p),float(slot.heading))
		v.damage_enabled=bool(config.get("damage",true))
		if player and config.has("condition"):v.model.health=clampf(float(config.condition),.35,1.0)
		if player:
			camera_targets.append(v)
		else:
			drivers[v.id]=ai
		progress[v.id]={"id":v.id,"name":"Player %d"%(i+1) if player else str(ai.profile.name),"player":player,"laps":0,"next_gate":0,"started":false,"lap_start":0.0,"best":null,"valid":true,"score":0.0,"chain":0.0,"chain_grace":0.0,"status":"ACTIVE","time":null,"segment_s":-1.0,"rank_s":-1.0,"resets":0,"last_gate":-1,"vehicle":vid,"livery":chosen}
	if mode=="lab":
		state="RUNNING"
	else:
		state="COUNTDOWN"
	if config.get("fast_start",false):
		countdown=0.0
	if camera_targets.is_empty():
		camera_targets.append(vehicles[0])
	return true

func _physics_process(dt: float) -> void:
	if paused or state=="RESULTS" or vehicles.is_empty():
		return
	if state=="COUNTDOWN":
		countdown-=dt
		if countdown<=0.0:
			state="RUNNING"
			record_sample()
		return
	timer+=dt
	track.wetness=move_toward(track.wetness,weather_target,dt*.1)
	track.update_weather()
	for i in range(vehicles.size()):
		var car := vehicles[i]
		var p: Dictionary = progress[car.id]
		if p.status!="ACTIVE":
			continue
		var input: Dictionary
		if i<player_count:
			input=router.sample(i)
			if input.reset:
				reset_car(car,p)
				continue
		else:
			var ai: RR_AIDriver = drivers[car.id]
			input=ai.sample(car,track,vehicles,dt,difficulty)
			if ai.reset_requested:
				reset_car(car,p)
				continue
		car.drive(input,dt,draft_for(car))
		service_pit(car,dt)
		if mode!="lab":
			update_progress(car,p,dt)
	effects.update_effects(vehicles,dt)
	if mode=="elimination" and timer>=next_elimination:
		next_elimination+=25.0
		var active := ranking().filter(func(p: Dictionary) -> bool: return p.status=="ACTIVE")
		if active.size()>1:
			mark(str(active.back().id),"ELIMINATED")
		if active.size()==2:
			mark(str(active.front().id),"FINISHED")
	if mode=="drift" and timer>=max_time:
		for p: Dictionary in progress.values():
			p.score+=p.chain
			p.chain=0.0
			if p.status=="ACTIVE":
				mark(p.id,"FINISHED")
	if mode!="lab":
		var active_count := 0
		var player_finished := false
		for p: Dictionary in progress.values():
			if p.status=="ACTIVE":
				active_count+=1
			elif p.player:
				player_finished=true
		if player_finished:
			finish_grace+=dt
		if active_count==0 or timer>=max_time or (finish_grace>=45.0 and mode!="drift"):
			for p: Dictionary in progress.values():
				if p.status=="ACTIVE":
					mark(p.id,"DNF")
			finalize()
	if record_replay and replay.size()<18000:
		sample_accum+=dt
		if sample_accum>=.05:
			sample_accum-=.05
			record_sample()
	if debug:
		queue_redraw()

func draft_for(car: RR_Vehicle) -> float:
	var f := Vector2.from_angle(car.model.heading)
	for other in vehicles:
		if other==car or not other.enabled or other.model.velocity.length()<5.0:
			continue
		var d := other.position-car.position
		if d.length()<75 and d.dot(f)>15 and absf(f.cross(d))<12 and f.dot(Vector2.from_angle(other.model.heading))>.94:
			# Static obstructions block drafting.
			var query := PhysicsRayQueryParameters2D.create(car.global_position,other.global_position,1)
			if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
				return .25*(1.0-d.length()/80.0)
	return 0.0

func update_progress(car: RR_Vehicle, p: Dictionary, dt: float) -> void:
	var expected := int(p.next_gate)
	if track.gate_crossed(expected,car.previous_position,car.position):
		p.last_gate=expected
		if expected==0:
			if p.started:
				p.laps+=1
				var elapsed := timer-float(p.lap_start)
				if p.valid and (p.best==null or elapsed<float(p.best)):
					p.best=elapsed
					lap_events.append({"id":car.id,"lap":p.laps,"seconds":elapsed,"start":p.lap_start,"finish":timer})
				if p.laps>=target_laps and mode in ["circuit","time_trial"]:
					mark(car.id,"FINISHED")
					return
			p.started=true
			p.lap_start=timer
			p.valid=true
		elif not track.spec.closed and expected==track.spec.gates.size()-1:
			mark(car.id,"FINISHED")
			return
		p.next_gate=(expected+1)%track.spec.gates.size()
	var proj := track.project(car.position,float(p.segment_s))
	if not is_inf(float(proj.distance)):
		p.segment_s=proj.s
		var lower := 0.0 if p.last_gate<0 else float(track.spec.gates[int(p.last_gate)].distance)
		var upper := float(track.spec.gates[int(p.next_gate)].distance)
		if upper<=lower and track.spec.closed:
			upper=track.route_length
		var s := float(proj.s)
		if p.last_gate<0:
			p.rank_s=-car.position.distance_to(RR_Catalog.vec(track.spec.gates[0].p))
		else:
			p.rank_s=float(p.laps)*track.route_length+clampf(s,lower,upper)
	if mode=="drift" and p.started:
		var speed := car.model.velocity.length()
		var slip := absf(wrapf(car.model.velocity.angle()-car.model.heading,-PI,PI))
		var aligned := Vector2.from_angle(float(proj.heading)).dot(car.model.velocity)>2.0
		if speed>5 and slip>.20 and slip<1.2 and aligned and float(proj.distance)<float(track.spec.width)*.5:
			p.chain+=speed*slip*dt*18.0
			p.chain_grace=.5
		else:
			p.chain_grace=float(p.chain_grace)-dt
			if float(p.chain_grace)<=0:
				p.score+=p.chain
				p.chain=0.0

func reset_car(car: RR_Vehicle,p: Dictionary) -> void:
	p.resets+=1
	p.valid=false
	p.chain=0.0
	var s := 0.0 if p.last_gate<0 else float(track.spec.gates[int(p.last_gate)].distance)+12
	var slot := track.sample(s)
	if p.last_gate<0:
		slot=track.spec.grid[vehicles.find(car)]
	var base: Vector2 = RR_Catalog.vec(slot.p) if slot.p is Array else slot.p
	var dir := Vector2.from_angle(float(slot.heading))
	for offset in [0.0,-22.0,22.0,-40.0,40.0]:
		var q := base+Vector2(-dir.y,dir.x)*float(offset)
		var blocked := false
		for other in vehicles:
			if other!=car and other.enabled and other.position.distance_to(q)<32.0:
				blocked=true
		if not blocked and track.surface_at(q)==track.spec.surface:
			car.spawn(q,float(slot.heading),false)
			p.segment_s=-1.0
			return

func mark(id: String,status: String) -> void:
	var p: Dictionary = progress[id]
	if p.status!="ACTIVE":
		return
	p.status=status
	p.time=timer
	if status=="FINISHED":
		finish_order.append(id)
	for car in vehicles:
		if car.id==id:
			car.enabled=false
			car.collision_layer=0
			car.collision_mask=0
			if status=="ELIMINATED":
				car.hide()
			break

func ranking() -> Array:
	var rows := progress.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if mode=="drift" and a.score!=b.score:
			return float(a.score)>float(b.score)
		if a.status=="FINISHED" or b.status=="FINISHED":
			if a.status!=b.status:
				return a.status=="FINISHED"
			return finish_order.find(a.id)<finish_order.find(b.id)
		if a.status!=b.status:
			return a.status=="ACTIVE" or (a.status=="DNF" and b.status=="ELIMINATED")
		if a.status=="ELIMINATED" and a.time!=b.time:
			return float(a.time)>float(b.time)
		if a.rank_s!=b.rank_s:
			return float(a.rank_s)>float(b.rank_s)
		return str(a.id)<str(b.id))
	return rows

func finalize() -> void:
	if state=="RESULTS":
		return
	state="RESULTS"
	var rows := ranking()
	for i in range(rows.size()):
		rows[i].place=i+1
		for car in vehicles:
			if car.id==rows[i].id:
				rows[i].distance_m=car.odometer_m
				rows[i].impacts=car.impacts
				break
	result={"run_id":run_id,"context":session_context,"track":track.spec.id,"revision":track.spec.revision,"physics":PHYSICS_REV,"mode":mode,"time":timer,"seed":seed_value,"rows":rows.duplicate(true),"lap_events":lap_events.duplicate(true)}
	record_sample()
	completed.emit(result.duplicate(true))

func record_sample() -> void:
	if not record_replay or replay.size()>=18000:
		return
	var poses := {}
	for car in vehicles:
		poses[car.id]={"p":[car.position.x,car.position.y],"angle":car.model.heading,"visible":car.visible,"status":progress[car.id].status}
	replay.append({"t":timer,"poses":poses,"wet":track.wetness})

func _draw() -> void:
	if not debug:
		return
	for car in vehicles:
		if drivers.has(car.id):
			var ai: RR_AIDriver=drivers[car.id]
			draw_line(car.position,ai.target,Color(1,.4,.2,.75),1)
			draw_circle(ai.target,4,Color.ORANGE)

func service_pit(car: RR_Vehicle, dt: float) -> void:
	var in_pit:=false
	for zone: Dictionary in track.spec.get("pits",[]):
		var a: Array=zone.rect
		var rect:=Rect2(float(a[0]),float(a[1]),float(a[2]),float(a[3]))
		if rect.has_point(car.position):in_pit=true;break
	var wait:=float(pit_cooldowns.get(car.id,0.0))
	if in_pit and car.model.velocity.length()<2.5:
		wait+=dt
		if wait>=3.0:
			car.model.tires=1.0
			car.model.boost=100.0
			if car.damage_enabled:car.model.health=1.0
	else:wait=0.0
	pit_cooldowns[car.id]=wait
```

## `scripts/replay.gd`

```gdscript
extends RefCounted
class_name RR_Replay
## Samples are visual data only; playback never advances physics, gates or rewards.
var samples: Array
var cursor := 0
var time := 0.0
var rate := 1.0
var playing := false

func _init(data: Array = []) -> void:
	samples=data

func duration() -> float:
	return float(samples.back().t) if not samples.is_empty() else 0.0

func seek(t: float) -> void:
	time=clampf(t,0,duration())
	var lo := 0
	var hi := maxi(0,samples.size()-1)
	while lo<hi:
		var mid := (lo+hi+1)/2
		if float(samples[mid].t)<=time:
			lo=mid
		else:
			hi=mid-1
	cursor=lo

func advance(dt: float) -> void:
	if playing:
		seek(time+dt*rate)
		if time>=duration():
			playing=false

func poses() -> Dictionary:
	if samples.is_empty():
		return {}
	var a: Dictionary=samples[cursor]
	var b: Dictionary=samples[mini(cursor+1,samples.size()-1)]
	var f := clampf((time-float(a.t))/maxf(.000001,float(b.t)-float(a.t)),0,1)
	var out := {}
	for id in a.poses:
		var p: Dictionary=a.poses[id]
		var q: Dictionary=b.poses.get(id,p)
		out[id]={"p":RR_Catalog.vec(p.p).lerp(RR_Catalog.vec(q.p),f),"angle":lerp_angle(float(p.angle),float(q.angle),f),"visible":p.visible}
	return out

static func extract_ghost(data: Array, racer: String, start: float, finish: float) -> Array:
	var out := []
	if finish<=start:
		return out
	for sample: Dictionary in data:
		if float(sample.t)>=start and float(sample.t)<=finish and sample.poses.has(racer):
			out.append({"t":float(sample.t)-start,"poses":{racer:sample.poses[racer].duplicate(true)}})
	return out
```

## `scripts/save_store.gd`

```gdscript
extends RefCounted
class_name RR_SaveStore
const MAX_BYTES := 32*1024*1024
static func read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()>MAX_BYTES:
		return null
	return JSON.parse_string(f.get_as_text())

static func safe_id(s: String) -> bool:
	if s.is_empty() or s.length()>128:
		return false
	for c in s:
		if not (c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"):
			return false
	return true

static func write(path: String, data: Variant) -> Error:
	if not path.begins_with("user://") or ".." in path:
		return ERR_INVALID_PARAMETER
	var content:=JSON.stringify(data,"\t",true,true)
	if content.to_utf8_buffer().size()>MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var base:=ProjectSettings.globalize_path(path.get_base_dir())
	var err:=DirAccess.make_dir_recursive_absolute(base)
	if err!=OK:
		return err
	var actual:=ProjectSettings.globalize_path(path)
	var temp:=actual+".tmp"
	var backup:=actual+".bak"
	var f:=FileAccess.open(temp,FileAccess.WRITE)
	if f==null:
		return FileAccess.get_open_error()
	f.store_string(content)
	f.flush()
	err=f.get_error()
	f.close()
	if err!=OK or read(temp)==null:
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(actual):
		# Preserve a validated previous file; never remove the current file until a copy succeeds.
		if read(actual)!=null:
			err=DirAccess.copy_absolute(actual,backup)
			if err!=OK:
				return err
		err=DirAccess.remove_absolute(actual)
		if err!=OK:
			return err
	err=DirAccess.rename_absolute(temp,actual)
	if err!=OK and FileAccess.file_exists(backup):
		DirAccess.copy_absolute(backup,actual)
	return err

static func recover(path: String) -> Variant:
	var v: Variant=read(path)
	return read(path+".bak") if v==null else v
```

## `scripts/track.gd`

```gdscript
extends Node2D
class_name RR_Track
const TILE := 16
var spec: Dictionary
var catalog: RR_Catalog
var road: Dictionary = {}
var points := PackedVector2Array()
var cumulative := PackedFloat32Array()
var route_length := 0.0
var wetness := 0.0
var wet_material: ShaderMaterial
var debug := false
var overlay: Sprite2D
var tiles := TileMapLayer.new()
var ground := TileMapLayer.new()
var prop_root := Node2D.new()
var zones: Array = []
var painted: Dictionary = {}

func setup(data: Dictionary, assets: RR_Catalog) -> bool:
	spec = data.duplicate(true)
	catalog = assets
	if int(spec.get("schema",0))!=1 or spec.get("points",[]).size()<2 or spec.get("grid",[]).is_empty():
		return false
	for p: Array in spec.points:
		points.append(RR_Catalog.vec(p))
	if spec.closed:
		points.append(points[0])
	cumulative.append(0.0)
	for i in range(1,points.size()):
		route_length += points[i].distance_to(points[i-1])
		cumulative.append(route_length)
	if route_length<=0.0:
		return false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ground)
	add_child(tiles)
	add_child(prop_root)
	ground.z_index=-3
	tiles.z_index=-2
	var gs := make_tileset(str(spec.ground_texture))
	var rs := make_tileset(str(spec.road_texture))
	if gs == null or rs == null:
		return false
	ground.tile_set=gs
	tiles.tile_set=rs
	wet_material=ShaderMaterial.new()
	wet_material.shader=preload("res://shaders/wet_surface.gdshader")
	tiles.material=wet_material
	for y in range(int(spec.size[1])):
		for x in range(int(spec.size[0])):
			ground.set_cell(Vector2i(x,y),0,Vector2i(9,2))
	for row: Array in spec.tiles:
		var cell := Vector2i(int(row[0]),int(row[1]))
		road[cell]=true
		tiles.set_cell(cell,0,Vector2i(int(row[2]),int(row[3])))
	for zone: Dictionary in spec.get("zones",[]):
		var a: Array=zone.rect
		var rect:=Rect2(float(a[0]),float(a[1]),float(a[2]),float(a[3]))
		var layer:=TileMapLayer.new()
		layer.tile_set=make_tileset(str(zone.texture))
		if layer.tile_set==null:return false
		layer.z_index=-1
		add_child(layer)
		for y in range(floori(rect.position.y/16),ceili(rect.end.y/16)):
			for x in range(floori(rect.position.x/16),ceili(rect.end.x/16)):
				layer.set_cell(Vector2i(x,y),0,Vector2i(9,2))
		zones.append({"rect":rect,"surface":zone.surface})
	var paint_layers: Dictionary={}
	for paint: Array in spec.get("paint_cells",[]):
		var cell:=Vector2i(int(paint[0]),int(paint[1]))
		var surface:=str(paint[2])
		if not paint_layers.has(surface):
			var layer:=TileMapLayer.new()
			var atlas_name: String={"asphalt":"race_track_2","dirt":"dirt_1","sand":"sand","grass":"grass"}.get(surface,"")
			layer.tile_set=make_tileset(atlas_name)
			if layer.tile_set==null:return false
			layer.z_index=-1
			add_child(layer)
			paint_layers[surface]=layer
		painted[cell]=surface
		paint_layers[surface].set_cell(cell,0,Vector2i(9,2))
	for p: Dictionary in spec.get("props",[]):
		if p.kind=="tire":
			add_tire(RR_Catalog.vec(p.p))
		elif p.kind=="barrier":
			add_barrier(p)
	add_wall(Rect2(-16,-16,float(spec.size[0])*16+32,16))
	add_wall(Rect2(-16,float(spec.size[1])*16,float(spec.size[0])*16+32,16))
	add_wall(Rect2(-16,0,16,float(spec.size[1])*16))
	add_wall(Rect2(float(spec.size[0])*16,0,16,float(spec.size[1])*16))
	return true

func make_tileset(name: String) -> TileSet:
	var tex := catalog.texture("res://assets/Wheels_in_pixels/Tilesets/"+name+".png")
	if tex==null or tex.get_size()!=Vector2(192,64):
		return null
	var ts := TileSet.new()
	ts.tile_size=Vector2i(TILE,TILE)
	var src := TileSetAtlasSource.new()
	src.texture=tex
	src.texture_region_size=Vector2i(TILE,TILE)
	for y in range(4):
		for x in range(12):
			if Vector2i(x,y)!=Vector2i(10,1):
				src.create_tile(Vector2i(x,y))
	ts.add_source(src,0)
	return ts

func add_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer=1
	body.collision_mask=0
	body.position=rect.get_center()
	var c := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size=rect.size
	c.shape=shape
	body.add_child(c)
	add_child(body)

func add_tire(p: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position=p
	body.collision_layer=1
	body.collision_mask=0
	var s := Sprite2D.new()
	s.texture=catalog.texture("res://assets/Wheels_in_pixels/Enviroment/tire.png")
	body.add_child(s)
	var c := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius=6.0
	c.shape=shape
	body.add_child(c)
	prop_root.add_child(body)

func surface_at(p: Vector2) -> String:
	var q := to_local(p)
	for zone: Dictionary in zones:
		if zone.rect.has_point(q):return str(zone.surface)
	var cell := Vector2i(floori(q.x/TILE),floori(q.y/TILE))
	if painted.has(cell):return str(painted[cell])
	if cell.x<0 or cell.y<0 or cell.x>=int(spec.size[0]) or cell.y>=int(spec.size[1]):
		return "offtrack"
	return str(spec.surface if road.has(cell) else spec.ground)

func sample(s: float) -> Dictionary:
	s=fposmod(s,route_length) if spec.closed else clampf(s,0,route_length)
	for i in range(points.size()-1):
		if s<=cumulative[i+1] or i==points.size()-2:
			var d := points[i+1]-points[i]
			return {"p":points[i]+d.normalized()*(s-cumulative[i]),"heading":d.angle(),"segment":i}
	return {"p":points[0],"heading":0.0,"segment":0}

func project(p: Vector2, previous: float = -1.0, window: float = 300.0) -> Dictionary:
	var best := INF
	var out := {"s":0.0,"p":points[0],"heading":0.0,"distance":INF}
	for i in range(points.size()-1):
		var d := points[i+1]-points[i]
		var frac := clampf((p-points[i]).dot(d)/d.length_squared(),0,1)
		var q := points[i]+d*frac
		var s := cumulative[i]+d.length()*frac
		if previous>=0.0:
			var gap := absf(s-previous)
			if spec.closed:
				gap=minf(gap,route_length-gap)
			if gap>window:
				continue
		var error := q.distance_squared_to(p)
		if error<best:
			best=error
			out={"s":s,"p":q,"heading":d.angle(),"distance":sqrt(error)}
	return out

func gate_crossed(i: int, before: Vector2, after: Vector2) -> bool:
	var g: Dictionary = spec.gates[i]
	var center := RR_Catalog.vec(g.p)
	var n := Vector2.from_angle(float(g.heading))
	var a := (before-center).dot(n)
	var b := (after-center).dot(n)
	if not (a<0.0 and b>=0.0 and b>a):
		return false
	var q := before.lerp(after,-a/(b-a))
	return absf((q-center).cross(n))<=float(g.width)*0.5

func set_debug(value: bool) -> void:
	debug=value
	queue_redraw()

func set_reference(path: String, opacity: float = 0.4) -> bool:
	var image := Image.new()
	if image.load(path)!=OK or image.get_width()>4096 or image.get_height()>4096:
		return false
	if overlay==null:
		overlay=Sprite2D.new()
		overlay.centered=false
		overlay.z_index=2
		add_child(overlay)
	overlay.texture=ImageTexture.create_from_image(image)
	overlay.modulate.a=clampf(opacity,0,1)
	return true

func _draw() -> void:
	if not debug or points.size()<2:
		return
	draw_polyline(points,Color(0.2,0.9,1,0.8),2)
	for g: Dictionary in spec.gates:
		var p := RR_Catalog.vec(g.p)
		var n := Vector2.from_angle(float(g.heading))
		var v := Vector2(-n.y,n.x)*float(g.width)*0.5
		draw_line(p-v,p+v,Color.YELLOW,2)
		draw_line(p,p+n*15,Color.ORANGE,2)
	for pit: Dictionary in spec.get("pits",[]):
		var a: Array=pit.rect
		draw_rect(Rect2(float(a[0]),float(a[1]),float(a[2]),float(a[3])),Color(0.3,1,0.7,.6),false,2)
	for slot: Dictionary in spec.grid:
		draw_circle(RR_Catalog.vec(slot.p),8,Color(0.3,1,0.5,0.7),false,2)

func add_barrier(prop: Dictionary) -> void:
	var body:=StaticBody2D.new()
	body.position=RR_Catalog.vec(prop.p)
	body.rotation=float(prop.get("heading",0))
	body.collision_layer=1
	body.collision_mask=0
	var tex:=catalog.texture("res://assets/Wheels_in_pixels/Enviroment/barrier_red.png")
	if tex==null:body.free();return
	var s:=Sprite2D.new()
	var atlas:=AtlasTexture.new()
	atlas.atlas=tex
	atlas.region=Rect2(posmod(roundi(-body.rotation/(PI/8.0)),8)*16,0,16,16)
	s.texture=atlas
	s.rotation=-body.rotation
	body.add_child(s)
	var c:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new()
	shape.size=Vector2(16,5)
	c.shape=shape
	body.add_child(c)
	prop_root.add_child(body)

func update_weather() -> void:
	if wet_material!=null:wet_material.set_shader_parameter("wetness",wetness)
```

## `scripts/vehicle.gd`

```gdscript
extends CharacterBody2D
class_name RR_Vehicle
var model: RR_VehicleModel
var definition: Dictionary
var livery: Dictionary
var track: RR_Track
var sprite := Sprite2D.new()
var id := ""
var enabled := true
var damage_enabled := true
var debug := false
var residual := false
var impacts := 0
var last_position := Vector2.ZERO
var previous_position := Vector2.ZERO
var odometer_m := 0.0
var contact_tick: Dictionary = {}
var shadow := Polygon2D.new()
var paint_material: ShaderMaterial

func setup(d: Dictionary, livery_id: String, assets: RR_Catalog, course: RR_Track, racer_id: String) -> bool:
	definition=d.duplicate(true)
	id=racer_id
	track=course
	if not definition.liveries.has(livery_id):
		return false
	livery=definition.liveries[livery_id]
	var tex := assets.texture(livery.path)
	if tex==null:
		return false
	model=RR_VehicleModel.new(definition.stats)
	collision_layer=2
	collision_mask=3
	motion_mode=CharacterBody2D.MOTION_MODE_FLOATING
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var shape := RectangleShape2D.new()
	shape.size=RR_Catalog.vec(definition.size_px)
	var col := CollisionShape2D.new()
	col.shape=shape
	add_child(col)
	var atlas := AtlasTexture.new()
	atlas.atlas=tex
	atlas.filter_clip=true
	atlas.region=Rect2(0,0,int(livery.frame_size[0]),int(livery.frame_size[1]))
	sprite.texture=atlas
	shadow.polygon=PackedVector2Array([Vector2(-shape.size.x*.5,-shape.size.y*.5),Vector2(shape.size.x*.5,-shape.size.y*.5),Vector2(shape.size.x*.5,shape.size.y*.5),Vector2(-shape.size.x*.5,shape.size.y*.5)])
	shadow.color=Color(0,0,0,.20)
	shadow.position=Vector2(2,3)
	add_child(shadow)
	add_child(sprite)
	paint_material=ShaderMaterial.new()
	paint_material.shader=preload("res://shaders/vehicle_finish.gdshader")
	sprite.material=paint_material
	return true

func spawn(p: Vector2, angle: float, full: bool = true) -> void:
	position=p
	model.reset(angle,full)
	rotation=angle
	velocity=Vector2.ZERO
	last_position=p
	previous_position=p
	refresh_art()

func set_livery(key: String, assets: RR_Catalog) -> bool:
	if not definition.liveries.has(key):
		return false
	var next: Dictionary = definition.liveries[key]
	var tex := assets.texture(next.path)
	if tex==null:
		return false
	livery=next
	(sprite.texture as AtlasTexture).atlas=tex
	refresh_art()
	return true

func drive(intent: Dictionary, dt: float, draft: float = 0.0) -> void:
	previous_position=position
	if not enabled:
		return
	var front := track.surface_at(global_position+RR_Catalog.vec(definition.anchors.front_axle).rotated(model.heading))
	var rear := track.surface_at(global_position+RR_Catalog.vec(definition.anchors.rear_axle).rotated(model.heading))
	var displacement := model.step(intent,front,rear,track.wetness,dt,draft)
	var old_angle := rotation
	# A rotated rectangle can overlap a nearby wall; revert angular motion if new orientation overlaps.
	rotation=model.heading
	if test_move(global_transform,Vector2.ZERO,null,0.08,true):
		rotation=old_angle
		model.heading=old_angle
		model.yaw*=0.4
	var collision := move_and_collide(displacement)
	if collision!=null:
		var other := collision.get_collider() as RR_Vehicle
		var tick := Engine.get_physics_frames()
		var key := str(other.get_instance_id()) if other!=null else str(collision.get_collider_id())
		if int(contact_tick.get(key,-1))!=tick:
			contact_tick[key]=tick
			var lever := (collision.get_position()-global_position)/RR_VehicleModel.PPM
			var impulse := model.impact(collision.get_normal(),other.model.velocity if other!=null else Vector2.ZERO,lever,float(other.model.stats.mass) if other!=null else INF,damage_enabled)
			if impulse.length_squared()>1:
				impacts+=1
				if other!=null:
					other.contact_tick[str(get_instance_id())]=tick
					other.model.velocity+=impulse/float(other.model.stats.mass)
					var other_arm := (collision.get_position()-other.global_position)/RR_VehicleModel.PPM
					other.model.yaw=clampf(other.model.yaw+other_arm.cross(impulse)/(float(other.model.stats.mass)*pow(float(other.model.stats.wheelbase),2)*.29),-3.8,3.8)
					if other.damage_enabled:
						other.model.health=maxf(.35,other.model.health-maxf(0.0,impulse.length()/float(other.model.stats.mass)-3.0)*.013)
					other.impacts+=1
		var remaining := collision.get_remainder().slide(collision.get_normal())*.65
		if remaining.length_squared()>.01:
			move_and_collide(remaining)
	velocity=model.velocity*RR_VehicleModel.PPM
	odometer_m+=position.distance_to(last_position)/RR_VehicleModel.PPM
	last_position=position
	refresh_art()

func refresh_art() -> void:
	var zero := deg_to_rad(float(livery.zero_deg))
	var step := TAU/16.0*float(livery.step_sign)
	var index := posmod(roundi(wrapf(model.heading-zero,-PI,PI)/step),16)
	var w := int(livery.frame_size[0])
	var h := int(livery.frame_size[1])
	(sprite.texture as AtlasTexture).region=Rect2(index*w,0,w,h)
	var frame_heading := zero+step*index
	sprite.rotation=-rotation+(wrapf(model.heading-frame_heading,-PI,PI) if residual else 0.0)
	paint_material.set_shader_parameter("wetness",track.wetness)
	if debug:
		queue_redraw()

func _draw() -> void:
	if not debug or model==null or model.telemetry.is_empty():
		return
	var half := RR_Catalog.vec(definition.size_px)*.5
	draw_rect(Rect2(-half,half*2),Color.YELLOW,false,1)
	var wheel := float(model.stats.wheelbase)*RR_VehicleModel.PPM*.5
	var f: Vector2 = model.telemetry.front_force
	var r: Vector2 = model.telemetry.rear_force
	draw_line(Vector2(wheel,0),Vector2(wheel,0)+f/float(model.stats.mass)*4,Color.CYAN,2)
	draw_line(Vector2(-wheel,0),Vector2(-wheel,0)+r/float(model.stats.mass)*4,Color.ORANGE,2)
```

## `scripts/vehicle_model.gd`

```gdscript
extends RefCounted
class_name RR_VehicleModel
## SI units, +X local forward, +Y local right. Pure simulation: use identical step in lab and races.
const G := 9.81
const PPM := 5.0
const RATIOS := [3.5, 2.2, 1.55, 1.19, 0.94, 0.75]
var stats: Dictionary
var velocity := Vector2.ZERO # world m/s
var heading := 0.0
var yaw := 0.0
var gear := 1
var rpm := 900.0
var previous_ax := 0.0
var boost := 100.0
var tires := 1.0
var health := 1.0
var shift_timer := 0.0
var reverse_timer := 0.0
var telemetry: Dictionary = {}

func _init(spec: Dictionary = {}) -> void:
	stats = spec.duplicate(true)

func reset(angle: float = 0.0, full: bool = true) -> void:
	heading = angle
	velocity = Vector2.ZERO
	yaw = 0.0
	previous_ax = 0.0
	gear = 1
	rpm = 900.0
	reverse_timer = 0.0
	shift_timer = 0.0
	if full:
		boost = 100.0
		tires = 1.0
		health = 1.0

static func intent() -> Dictionary:
	return {"throttle":0.0,"brake":0.0,"steer":0.0,"handbrake":false,"boost":false,"shift":0,"manual":false,"abs":true,"tcs":true,"absolute":false,"angle":0.0}

static func surface_mu(name: String, wetness: float, loose: float) -> float:
	var base: float = {"asphalt":1.0,"dirt":0.68,"grass":0.48,"sand":0.40,"offtrack":0.32}.get(name,0.32)
	if name != "asphalt":
		base = minf(0.92, base * loose)
	return base * lerpf(1.0, 0.72 if name == "asphalt" else 0.8, clampf(wetness,0.0,1.0))

static func tire_force(fx: float, fy: float, limit: float) -> Vector2:
	return Vector2(fx, fy).limit_length(maxf(0.0,limit))

func step(input: Dictionary, front_surface: String, rear_surface: String, wet: float, dt: float, draft: float = 0.0) -> Vector2:
	var fwd := Vector2.from_angle(heading)
	var right := fwd.orthogonal() * -1.0 # Vector2.orthogonal is (y,-x); local right is (-y,x).
	var u := velocity.dot(fwd)
	var v := velocity.dot(right)
	var speed := velocity.length()
	var throttle := clampf(float(input.get("throttle",0)),0,1)
	var brake := clampf(float(input.get("brake",0)),0,1)
	var steer := clampf(float(input.get("steer",0)),-1,1)
	var mass := float(stats.mass)
	var wb := float(stats.wheelbase)
	var front := float(stats.front_weight)
	var lf := wb * (1.0-front)
	var lr := wb * front
	var bike := bool(stats.bike)
	if input.get("absolute",false):
		steer = clampf(wrapf(float(input.angle)-heading,-PI,PI)*1.5,-1,1)
	var delta := steer * deg_to_rad(float(stats.steer_deg)) * lerpf(1.0,0.40,clampf(speed/float(stats.top),0,1))
	if bike:
		# Lean proxy and countersteer transient; narrower and less stable than four-wheel vehicles.
		delta *= lerpf(1.0,0.72,clampf(speed/30.0,0,1))
	if brake > 0.1 and absf(u) < 0.7 and throttle < 0.1:
		reverse_timer += dt
	elif brake < 0.1 or throttle > 0.1:
		reverse_timer = 0.0
	var reversing := reverse_timer > 0.25 or (u < -0.7 and brake > 0.1 and throttle < 0.1)
	if reversing:
		gear = -1
	elif gear < 1:
		gear = 1
	var final_drive := float(stats.get("final_drive",1.0))
	shift_timer = maxf(0.0,shift_timer-dt)
	if gear > 0:
		var ratio := float(RATIOS[gear-1])*final_drive
		rpm = clampf(900.0 + absf(u)*ratio*78.0,900,7600)
		if not stats.electric and shift_timer <= 0.0:
			var change := int(input.get("shift",0)) if input.get("manual",false) else (1 if rpm>6800 else (-1 if rpm<2600 else 0))
			var next := clampi(gear+change,1,RATIOS.size())
			if next != gear:
				gear = next
				shift_timer = 0.18
	else:
		rpm = clampf(900+absf(u)*220,900,6000)
	var torque := 1.0 if stats.electric else lerpf(0.70,1.06,1.0-absf(rpm-4600.0)/4600.0) * lerpf(1.0,0.68,float(maxi(gear,1)-1)/5.0)
	var request := throttle * float(stats.accel) * torque * health * (0.55 if shift_timer>0 else 1.0)
	if brake > 0.0:
		request = -float(stats.brake)*brake*signf(u) if absf(u)>0.3 else 0.0
	if reversing:
		request = -float(stats.accel)*0.42*brake
	elif u < -0.35 and throttle > 0.0:
		request = float(stats.brake)*throttle
	var boosting: bool = input.get("boost",false) and boost>0.0 and throttle>0.1 and brake<0.1 and u>=0.0
	if boosting:
		request += 4.0
		boost = maxf(0.0,boost-35.0*dt)
	else:
		boost = minf(100.0,boost+8.0*dt)
	# Axle vertical loads: longitudinal transfer + speed-dependent aero load.
	var cg := float(stats.get("cg_height",0.48 if not bike else 0.62))
	var down := float(stats.downforce)*mass*speed*speed
	var nf := clampf(mass*G*front - mass*previous_ax*cg/wb + down*front, mass*G*0.12, mass*G*0.88+down)
	var nr := maxf(mass*G+down-nf,mass*G*0.12)
	var muf := float(stats.mu)*surface_mu(front_surface,wet,float(stats.loose_grip))*lerpf(0.62,1.0,tires)
	var mur := float(stats.mu)*surface_mu(rear_surface,wet,float(stats.loose_grip))*lerpf(0.62,1.0,tires)
	var hand: bool = input.get("handbrake",false)
	if hand:
		mur *= 0.50
	# Use slip angles and combined friction limits; denominator smooths the standstill singularity.
	var af := atan2(v+lf*yaw,maxf(absf(u),2.0))-delta*signf(u if absf(u)>0.1 else ( -1.0 if reversing else 1.0))
	var ar := atan2(v-lr*yaw,maxf(absf(u),2.0))
	var stiffness := 6.0 if bike else 7.5
	var fyf := -af*nf*stiffness
	var fyr := -ar*nr*stiffness
	var bias := clampf(float(stats.get("brake_bias",0.62)),0.35,0.75) if brake>0.1 and not reversing else float(stats.front_drive)
	# AWD split can redistribute longitudinal demand when one axle has spare traction.
	var fx_total := request*mass
	var fxf := fx_total*bias
	var fxr := fx_total*(1-bias)
	if hand and u>0.1:
		fxr -= mass*2.8
	if input.get("abs",true) and brake>0.1 and not reversing:
		fxf = clampf(fxf,-muf*nf*.90,muf*nf*.90)
		fxr = clampf(fxr,-mur*nr*.90,mur*nr*.90)
	if input.get("tcs",true) and throttle>0.1:
		fxf = minf(fxf,muf*nf*.95)
		fxr = minf(fxr,mur*nr*.95)
	var tf := tire_force(fxf,fyf,muf*nf).rotated(delta)
	var tr := tire_force(fxr,fyr,mur*nr)
	# Semi-implicit yaw integrator. A low-speed bicycle blend avoids oscillating when parking.
	var inertia := mass*wb*wb*(0.24 if bike else 0.29)
	var target_yaw := u/wb*tan(delta)
	var dyn_yaw := clampf(yaw + (lf*tf.y-lr*tr.y)/inertia*dt,-3.8,3.8)
	yaw = lerpf(target_yaw,dyn_yaw,smoothstep(2.0,6.0,absf(u)))
	var aero := float(stats.accel)*0.40*pow(speed/maxf(1.0,float(stats.top)),2)*(1.0-clampf(draft,0,0.35))
	var drag := (0.22 + aero + (1.0-minf(1.0,minf(muf,mur)))*0.65)*signf(u)
	var ax := (tf.x+tr.x)/mass-drag
	var ay := (tf.y+tr.y)/mass
	var new_u := u+ax*dt
	if not reversing and brake>0 and signf(new_u)!=signf(u):
		new_u = 0.0
	if not reversing and throttle>0.0 and u<0 and new_u>0:
		new_u = 0.0
	var top := float(stats.top) * (1.12 if boosting else 1.0) * lerpf(0.55,1.0,minf(1.0,minf(muf,mur)/float(stats.mu)))
	if new_u>top:
		new_u = move_toward(new_u,top,9.0*dt)
	new_u = maxf(new_u,-8.0)
	# At parking speed reduce sideways chatter; at speed preserve momentum and slip.
	var new_v := v+ay*dt
	if speed<1.5:
		new_v = move_toward(new_v,0.0,5.0*dt)
	if absf(new_u)<0.1 and throttle<0.1 and not reversing:
		new_u = 0.0
	velocity = fwd*new_u + right*new_v
	heading = wrapf(heading+yaw*dt,-PI,PI)
	previous_ax = ax
	tires = maxf(0.15,tires-(absf(af)+absf(ar))*speed*0.000018*dt)
	telemetry = {"speed_kmh":velocity.length()*3.6,"u":new_u,"v":new_v,"yaw":yaw,"rpm":rpm,"gear":gear,"front_load":nf,"rear_load":nr,"front_force":tf,"rear_force":tr,"front_slip":af,"rear_slip":ar,"front_mu":muf,"rear_mu":mur,"boost":boost,"tires":tires,"health":health,"surface":front_surface,"steer":delta,"throttle":throttle,"brake":brake}
	return velocity*PPM*dt

func impact(normal: Vector2, other_velocity: Vector2 = Vector2.ZERO, lever: Vector2 = Vector2.ZERO, other_mass: float = INF, damage: bool = true) -> Vector2:
	var closing := (velocity-other_velocity).dot(normal)
	if closing>=0.0:
		return Vector2.ZERO
	var mass := float(stats.mass)
	var j := -(1.15)*closing/(1.0/mass+(0.0 if is_inf(other_mass) else 1.0/other_mass))
	var impulse := normal*j
	velocity += impulse/mass
	yaw = clampf(yaw+lever.cross(impulse)/(mass*pow(float(stats.wheelbase),2)*0.29),-3.8,3.8)
	if damage:
		health = maxf(0.35,health-maxf(0.0,-closing-3.0)*0.013)
	return -impulse
```

## `shaders/vehicle_finish.gdshader`

```glsl
shader_type canvas_item;
// Optional restrained sheen; no hue replacement without an authored paint mask.
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float finish_strength : hint_range(0.0,0.25) = 0.10;
void fragment() {
 vec4 src = COLOR;
 float band = pow(max(0.0,1.0-abs(UV.y-0.32)*6.0),3.0);
 src.rgb = mix(src.rgb,vec3(0.75,0.84,0.93),band*wetness*finish_strength*src.a);
 COLOR = src;
}
```

## `shaders/wet_surface.gdshader`

```glsl
shader_type canvas_item;
uniform float wetness : hint_range(0,1) = 0.0;
varying vec2 world_pixel;
void vertex(){world_pixel=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;}
void fragment(){
 vec4 c=COLOR;
 vec2 p=floor(world_pixel/2.0);
 float n=fract(sin(dot(floor(p/18.0),vec2(127.1,311.7)))*43758.5453);
 float patch=smoothstep(0.45,0.92,n);
 c.rgb*=1.0-0.18*wetness;
 c.rgb=mix(c.rgb,c.rgb+vec3(0.045,0.055,0.070),wetness*patch);
 COLOR=c;
}
```

## `tests/test_tools.py`

```python
import copy, hashlib, json, math, os, sys, tempfile, unittest, zipfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from import_assets import ROOT,inspect_pack,ROAD_MASKS
from track_author import build,reverse,validate,mask_at,MASK_TO_ATLAS,intersects
from build_tracks import SPECS
from PIL import Image

class TrackTests(unittest.TestCase):
 def test_all_47_masks(self):
  actual=set()
  directions=[(0,-1),(1,0),(0,1),(-1,0),(1,-1),(1,1),(-1,1),(-1,-1)]
  for m in range(256):
   actual.add(mask_at({(0,0)}|{p for i,p in enumerate(directions) if m&(1<<i)},0,0))
  self.assertEqual(actual,set(MASK_TO_ATLAS));self.assertEqual(len(actual),47)
 def test_stock_geometry(self):
  for spec in SPECS:
   with self.subTest(spec=spec['id']):
    t=build(spec);self.assertTrue(validate(t));self.assertEqual(t,build(spec))
    if spec['closed']:
     r=reverse(t);self.assertTrue(validate(r));self.assertNotEqual(r['revision'],t['revision']);self.assertAlmostEqual(r['length_px'],t['length_px']);self.assertEqual(r['points'][0],t['points'][0])
 def test_generated_files(self):
  registry=json.loads((ROOT/'data/track_registry.json').read_text());self.assertEqual(len(registry['tracks']),9)
  for r in registry['tracks']:
   t=json.loads((ROOT/'data/tracks'/f"{r['id']}.json").read_text());self.assertTrue(validate(t));self.assertEqual(r['revision'],t['revision'])
 def test_invalid_grid(self):
  t=build(SPECS[0]);t['grid'][1]=copy.deepcopy(t['grid'][0]);self.assertRaises(ValueError,validate,t)
 def test_invalid_mask(self):
  t=build(SPECS[0]);t['tiles'][0][2:]=[10,1];self.assertRaises(ValueError,validate,t)
 def test_bad_spec(self):
  for key,value in [('id','../bad'),('road_width',0),('points',[[200,200],[200,200]])]:
   s=dict(SPECS[0]);s[key]=value;self.assertRaises(ValueError,build,s)
 def test_intersections(self):self.assertTrue(intersects([0,0],[10,10],[0,10],[10,0]));self.assertFalse(intersects([0,0],[10,0],[0,10],[10,10]))
 def test_drag_distance(self):self.assertAlmostEqual(build(SPECS[-1])['length_px']/5,402.336,places=3)
 def test_geometry_reference(self):
  t=build(SPECS[0]);self.assertEqual(len(t['grid']),8);self.assertTrue(all(g['width']>0 for g in t['gates']))

class AssetTests(unittest.TestCase):
 def setUp(self):
  self.zip=os.getenv('RR_ASSET_ZIP')
  if not self.zip:self.skipTest('Set RR_ASSET_ZIP to the authorized Wheels in Pixels ZIP.')
 def test_asset_catalog(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d);catalog=inspect_pack(self.zip,p,True);self.assertEqual(catalog['counts'],{'vehicles':26,'liveries':195,'textures':224});self.assertEqual(len(catalog['vehicles']['Hyper_Electric_Future']['liveries']),1)
   self.assertEqual(catalog['vehicles']['Compact_Rally_Hatch']['liveries']['default']['zero_deg'],0)
   hist={}
   for v in catalog['vehicles'].values():
    for l in v['liveries'].values():
     k=tuple(l['frame_size']);hist[k]=hist.get(k,0)+1;self.assertEqual(len(l['alpha_bounds']),16)
     dest=p/l['path'].removeprefix('res://');self.assertTrue(dest.is_file())
    self.assertTrue((p/v['thumbnail'].removeprefix('res://')).exists())
   self.assertEqual(hist,{(46,54):173,(46,55):14,(32,32):8})
   for path,t in catalog['textures'].items():self.assertEqual(hashlib.sha256((p/t['path'].removeprefix('res://')).read_bytes()).hexdigest(),t['sha256'])
   # Confirm 47 non-empty road tiles and the known empty tile for 10 supplied atlases.
   for n in ['race_track_1','race_track_2','race_track_3','grass','grass2','grass3','dirt_1','dirt_2','sand','sand_clean']:
    im=Image.open(p/'assets/Wheels_in_pixels/Tilesets'/f'{n}.png').convert('RGBA')
    for x,y in MASK_TO_ATLAS.values():self.assertIsNotNone(im.crop((16*x,16*y,16*x+16,16*y+16)).getchannel('A').getbbox(),(n,x,y))
 def test_safe_zip(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'unsafe.zip'
   with zipfile.ZipFile(p,'w') as z:z.writestr('Wheels_in_pixels/../escape.png',b'bad')
   self.assertRaises(ValueError,inspect_pack,p,Path(d),True)

if __name__=='__main__':unittest.main(verbosity=2)
```

## `tests/run_ai.gd`

```gdscript
extends SceneTree
## Actual shared race session, same movement/collision/AI code as player races. Use --disable-render-loop --fixed-fps 60.
var catalog:=RR_Catalog.new()
var session: RR_RaceSession
var output: Array=[]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	if not catalog.load_catalog():quit(1);return
	if not catalog.verify_all().is_empty():printerr("Asset load error");quit(1);return
	for track_id in ["redline_gp","copper_rally","desert_dunes"]:
		for wet in [0.0,1.0]:
			for seed_value in [1,2]:
				var data: Variant=RR_Catalog.read_json("res://data/tracks/"+track_id+".json")
				session=RR_RaceSession.new()
				root.add_child(session)
				if not session.setup(catalog,data,{"players":0,"count":8,"mode":"circuit","laps":1,"seed":seed_value,"wetness":wet,"max_time":180,"fast_start":true}):quit(1);return
				session.record_replay=false
				session.effects.enabled=false
				var report: Dictionary=await session.completed
				var finished:=0
				var impacts:=0
				var resets:=0
				for row: Dictionary in report.rows:
					finished+=int(row.status=="FINISHED")
					impacts+=int(row.impacts)
					resets+=int(row.resets)
				output.append({"track":track_id,"wetness":wet,"seed":seed_value,"finished":finished,"impacts":impacts,"resets":resets,"time":report.time,"rows":report.rows})
				await process_frame
				session.free()
				await process_frame
	var err:=RR_SaveStore.write("user://qa/ai_matrix.json",output)
	var low:=0
	for r: Dictionary in output:
		if int(r.finished)<6:low+=1
	print("AI matrix: ",output.size()," scenarios, ",low," below minimum 6/8 finishers")
	quit(0 if err==OK and low==0 else 1)
```

## `tests/run_all.gd`

```gdscript
extends SceneTree
## Run: godot --headless --path . --script res://tests/run_all.gd
var failed := 0
var checked := 0
func check(value: bool,message: String) -> void:
	checked+=1
	if not value:
		failed+=1
		printerr("FAIL: "+message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var catalog:=RR_Catalog.new()
	if not catalog.load_catalog():quit(1);return
	check(catalog.ids().size()==26,"26 roster entries")
	var stats: Dictionary=catalog.definition("Hachiroku_Drifter").stats
	var m:=RR_VehicleModel.new(stats)
	var intent:=RR_VehicleModel.intent()
	intent.throttle=1.0
	for i in range(600):m.step(intent,"asphalt","asphalt",0,1.0/60.0)
	check(m.velocity.length()>5.0 and m.velocity.is_finite(),"accelerates with finite velocity")
	check(absf(m.velocity.y)<.001,"straight motion")
	check(RR_VehicleModel.surface_mu("asphalt",1,1)<RR_VehicleModel.surface_mu("asphalt",0,1),"wet surface grip loss")
	check(RR_VehicleModel.surface_mu("sand",0,1)<RR_VehicleModel.surface_mu("dirt",0,1),"sand slower grip")
	check(RR_VehicleModel.tire_force(100,100,50).length()<=50.01,"combined friction circle")
	intent=RR_VehicleModel.intent()
	intent.brake=1.0
	for i in range(1500):
		m.step(intent,"asphalt","asphalt",0,1.0/60.0)
		if m.velocity.length()<.35:break
	check(m.velocity.length()<.35,"brake to stop")
	for i in range(120):m.step(intent,"asphalt","asphalt",0,1.0/60.0)
	check(m.velocity.x<0,"reverse only after stop/hold")
	var results:=RR_Benchmarks.all(catalog)
	check(results.size()==26,"all roster benchmarked")
	for id in results:
		check(float(results[id].dry.peak_kmh)>10.0 and is_finite(float(results[id].dry.peak_kmh)),"finite benchmark "+str(id))
	var report_err:=RR_SaveStore.write("user://qa/vehicle_benchmarks.json",results)
	check(report_err==OK,"benchmark report")
	var career:=RR_Career.new(catalog,true)
	check(career.choose_starter("Classic_Bug"),"starter transaction")
	check(not career.choose_starter("Classic_Bug"),"no duplicate starter")
	check(career.eligible(RR_Career.EVENTS[0],career.profile.active),"starter D event eligible")
	var old:=int(career.profile.credits)
	check(career.buy_equip(career.profile.active,"race_tires"),"purchase tires")
	check(career.buy_equip(career.profile.active,"race_tires"),"re-equip tires")
	check(int(career.profile.credits)==old-1500,"re-equip not charged twice")
	check(career.tune(career.profile.active,{"brake_bias":.99},"track"),"bounded tuning")
	check(float(career.effective(career.profile.active).brake_bias)<=.75,"brake bias cap")
	var replay:=RR_Replay.new([{"t":0.0,"poses":{"a":{"p":[0,0],"angle":3.1,"visible":true}}},{"t":1.0,"poses":{"a":{"p":[10,0],"angle":-3.1,"visible":true}}}])
	replay.seek(.5)
	check(absf(float(replay.poses().a.p.x)-5)<.001,"replay interpolation")
	check(absf(absf(float(replay.poses().a.angle))-PI)<.05,"wrap-aware heading")
	print("RR unit checks ",checked,"; failures ",failed)
	quit(0 if failed==0 else 1)
```

