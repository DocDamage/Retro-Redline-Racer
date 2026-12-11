# Retro Redline — implementation kit v2

This is a source implementation kit for the supplied Retro Redline plan, not a verified finished game. It contains complete source files for the new development tools and an integrated Godot development shell, an actual asset inventory, generated track data, and test runners. The original commercial asset PNGs are deliberately excluded from the distribution; import your own original ZIP locally. No binary or paid dependency is needed other than your own installed Godot and existing assets.

## Start on Windows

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

## Custom courses

In Track Studio, give the course a unique lowercase ID and choose **Export track**. In Retro Redline, select **Import custom course** and open that JSON file. The course stays in your local track list between launches. The mode picker shows the modes supported by the selected course. Use a new course ID to import an edited copy alongside the original.

In the in-game course editor, use **Export course JSON** to write the current valid layout, then **Open exports folder** to find the file. The filename includes the course revision, so earlier exports remain available. Import the file through Quick Race on the other installation.

In Quick Race, open **Manage custom courses** to archive a course from the race list or restore it later. Archived courses keep their saved revision. Records remain available for that revision, and saved replays that include a course snapshot can still play while the course is archived.

Select a course and choose **Open course editor** to edit it inside the game. Shipped courses open as editable copies. **Save course** puts a validated course in the race picker. Choose **Test drive** to drive the current draft, then **Open course editor** to return to the same editing session.

Choose **Focus canvas** for keyboard or controller editing. Move with the arrows or D-pad, apply with Enter or A, erase with Delete or X, and leave the canvas with Esc or B. Press Apply a second time to finish moving a route point or gate. Road Brush and Road Eraser rebuild the road atlas and validate the track before it can be driven.

Use **Move or remove prop** to select a barrier, then apply its angle and color. **Draw pit or hazard** adds a rectangular service zone, oil patch, or puddle. Directional pits require the driver to face into the lane. Saved weather, time of day, mode, and lap defaults populate Quick Race setup for the custom course.

## Race records and replays

Eligible Quick Race results update a local personal record for the active course revision, car build, weather, and rules. **Show matching personal record** retrieves it for the current race. Use **Save replay** on the results screen, then choose the saved run and select **Open saved replay**. Saved replay playback requires the original course revision.

The main menu opens Quick Race, Career, Sandbox, Vehicle Lab, Course Editor, Replays and Records, and Settings. Quick Race includes vehicle, livery, course, race mode, player slots, lap count, and grid size. During a race, press **Esc** or **Start** to open the pause menu.

**Settings → Display and driving** saves fullscreen, VSync, camera, effects, and driving aids. **Settings → Race HUD** controls the optional display panels while race warnings remain visible. With Launch Control enabled, hold throttle and brake at **GO**, then release the brake promptly. Driving-school tests use fixed aids.

Sandbox gives you all 26 vehicles and their compatible parts for the current game session. Garage and Dealership test drives return to the same screen without updating the career save.

The Events page follows the career road: four chapters from Rookie to the Nemesis final, with the next event picked for you. Every event stays open; side events are marked.

Quick Race and the Dealership open on **Featured cars**, a curated 45-car roster (`tools/pick_hero_roster.py`). Typing a search still finds any car, and the pack picker shows the full roster.

**Settings → Display and driving → Catch-up** keeps the pack close in Quick Race: rivals far ahead of you ease off slightly and those far behind push a little. It is off by default and never applies in career events.

Career class eligibility uses dry vehicle-lab measurements of acceleration, top speed, braking, and cornering. Installed parts and tuning feed the same simulation used in races. Used condition affects driving while class comparisons use a fully serviced build.

In **Career → Events and licenses**, National D requires braking to a full stop inside the marked box. Club C unlocks after National D and uses a timed asphalt-and-dirt course in the wet. The best medal persists for each test.

## Testing and export

Compatibility is the default renderer. On a supported Vulkan GPU, add `--rendering-method forward_plus --rendering-driver vulkan` to use Forward+. The High effects setting enables HDR 2D in that renderer. Day, Sunset, and Night are available in both renderers.

Run the local validation gate from PowerShell after setup. It saves logs under `build/validation/` and checks both process exit codes and Godot errors.

```powershell
& .\tools\validate.ps1 -Godot $Godot -AssetZip $AssetZip -Export
```

Use `-Full` to include the AI matrices and additional headless race scenarios. Use `-Rendered` to include audio output and 1080p performance. Use `-Offline` to check the Windows EXE in a temporary AppContainer with no network capabilities. Run `python tools/verify_offline.py` to perform only that check on the current export. `-AssetZip` is optional. Without that path or `RR_ASSET_ZIP`, the Python ZIP inventory test skips. The Windows export requires the matching Godot templates.

```powershell
& $Godot --headless --path . --script res://tests/run_all.gd
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_ai.gd
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_ai.gd -- extended
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_ai.gd -- launch_circuits
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_ai.gd -- launch_stages
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --ghost
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --championship
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --career
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --drag
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --elimination
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --rally
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --editor-rally
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --max-grid
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_vertical_slice.gd -- --split-race
& $Godot --headless --path . --disable-render-loop --fixed-fps 60 --script res://tests/run_license.gd
& $Godot --path . --resolution 1920x1080 --script res://tests/run_render_performance.gd
& $Godot --path . --resolution 800x450 --script res://tests/run_audio_output.gd
# Install matching Godot export templates before this command.
New-Item -ItemType Directory -Force build | Out-Null
& $Godot --headless --path . --export-release 'Windows Desktop' build/RetroRedline.exe
```

Check the full import and test logs for script errors. The AI runner writes `user://qa/ai_matrix.json`, the vertical slice writes `user://qa/vertical_slice_report.json`, and the unit runner writes `user://qa/vehicle_benchmarks.json`. These artifacts, player profiles, replays, and lab tunes stay in local user data. See `docs/TEST_MATRIX.md` for current acceptance results.

The rendered performance runner measures eight-car solo and split-screen races at 1080p and writes `user://qa/render_performance_gl_compatibility.json` with the default renderer. Append `-- split-high` to measure High effects with two active headlight shadows on rainy Harbor Loop. That workload writes `user://qa/render_performance_gl_compatibility_split-high.json`. Append `-- weather` to measure three High-effects split-screen workloads on dressed courses: full puddles on Rainmarket, wet mud on Copper Rally and snow on Glacier Stage (`-- puddles`, `-- mud` or `-- snow` runs one). It writes `render_performance_gl_compatibility_weather.json`. Every workload forces a 1920×1080 window and records prop count, puddle level, terrain detail and peak spray particles.

Run the content check against the exported executable to verify that the package can start stock and reloaded custom courses from a directory containing only the executable.

```powershell
& .\build\RetroRedline.exe --log-file "$env:TEMP\retro_redline_content.log" -- --verify-content
```

The log should report 557 vehicles, 755 textures, 726 liveries, 51 courses, and `stock=true, custom=true`. The check resolves each manifest texture, instantiates each stock course, and starts races with vehicles from both added packs.

Quick Race, Sandbox, and the Dealership have filters for Wheels in Pixels, Top-Down Cars 500+, and Iconic Cars. The expanded roster includes all 522 numbered sprites and all nine vehicles cut from the Iconic Cars sheet. Run `python tools/import_extra_vehicles.py "assets/Top-Down Cars 500+.zip" "assets/free_iconic_cars.zip"` after the base import to regenerate their 16-direction atlases. The ZIP files stay intact. Added vehicle stats are game presets derived from their silhouettes and still need handling review.

Rerunning the import overwrites the roster tuning and the enhanced sprites. Afterward, run these three steps in order:

```powershell
python tools/tune_roster.py --calibrate
godot_console --headless --path . --script res://tools/bake_ratings.gd
python tools/enhance_sprites.py
```

`tune_roster.py` assigns each vehicle a tier, a specialty and its own stats. `bake_ratings.gd` measures every vehicle and stores the classes the dealer shows. Repeat the first two until the bake reports no tier and class mismatches. `enhance_sprites.py` rebuilds the 16-direction atlases from `.sprite_sources/`, adding lights and an outline drawn with the Aseprite CLI when available, or in Python otherwise.

Courses can list `structures` in their track spec in `tools/build_tracks.py`. A bridge is `{"kind":"bridge","p":[x,y],"heading":radians,"length":px,"width":px,"ramp":px}`, and a jump ramp is `{"kind":"ramp","p":[x,y],"heading":radians,"length":px,"width":px,"lift":0.3–1.6}`. The route may cross itself only beneath a bridge. In the game, the course editor's **Bridge or jump ramp** tool places them on the road under the cursor.

Surfaces and trackside art come from three generators. `python tools/terrain_textures.py` derives the snow, ice, snowy-road and winter-road tilesets in `assets/generated/tilesets/` from the supplied tile shapes. `python tools/make_props.py` draws the 30 trackside props in `assets/generated/props/` (grandstands, pit building, billboards, tire walls, brake boards, marshal posts, light and camera towers, trees, pines, snowbanks, rocks, cacti, hay bales, spectators, start lights and a gravel tile) by running `tools/aseprite/trackside_props.lua` in the Aseprite CLI. Each course is dressed with these props at load by `scripts/track_scenery.gd`, from its theme (`"scenery"` in the spec: `circuit`, `rally`, `desert`, `winter` or `none`; otherwise inferred from its surfaces). Zones may set `"shape":"patch"` for an irregular blob inside their rect, and `"road_only":true` to cover only road cells.

The local build uses all 30 Racing Music Vol. 1 tracks, with six menu tracks and 24 race tracks. Drive & Destroy SFX Lite supplies the mechanical countdown, horn at GO, tire squeal, and other racing cues. Combustion engines crossfade four sedan RPM recordings, with different pitch and blend settings for muscle, off-road, rally, and supercars. Electric and motorcycle engines use synthesized loops.

To reconstruct the audio from the supplied packages, run `python tools/extract_audio.py` with an FFmpeg build that includes `libmp3lame`. The extractor reads the inline PCM from Unreal SoundWaves and encodes full-length MP3s for Godot. All 27 Unity WAVs are available under Settings → Audio → Drive & Destroy sound library. The race mix uses its driving cues, including a roadblock crash for hard barrier hits and a wind bed that rises with speed. The original libraries stay outside the Windows export. The packaged content check reports the sound library, one-shot, soundtrack, and loop counts.

## Source authority

`Retro_Redline_Development_Plan_v2.md` is the updated specification including complete implementation source listings. The actual source files in this archive are the canonical editable implementation. The supplied plan is retained in `docs/ORIGINAL_PLAN.md`. All work from the original plan remains required except where an explicit v2 decision supersedes a technical assumption. Additional career features are code-backed development implementations, not a promise of finished production screens. The source conversation and original referenced GDD were not supplied in this turn. Continue development from the existing repository if present; use this kit as a reference and merge modules, not as a replacement for existing work.
