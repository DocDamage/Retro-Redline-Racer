# Retro Redline — Master development plan

**Status:** Implementation specification and static audit, ready for an IDE agent.  
**Engine:** Godot 4 (pin the exact installed compatible version during RR-00; `TileMapLayer` requires Godot 4.3 or later).  
**Language:** Typed GDScript, Godot `.tscn` scenes and `.tres` resources, Godot canvas shaders.  
**Source:** `reference/original_transcript.md` (Gemini conversation, 3,465 logical lines including final fence). References `Lx–Ly` in these documents identify source line numbers, not new code.  
**Scope boundary:** This package is not a playable game. It includes no verified asset images, Godot scenes, or compiled/tested project. All included code extracts are unchanged reference fragments. Corrections below are mandatory implementation requirements, not claims that fixes have already been run.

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

Inspect `Wheels_in_pixels.zip` (or already extracted folder), `README_Grid_Sizes.txt`, exact paths, PNG dimensions and alpha, sheet orientation and frame order. Use a local asset scan tool or Godot EditorScript to write deterministic asset reports with hashes, dimensions, IDs, paths, orientation, frame rectangles, default livery, collision bounds and marker positions. Human-review sprite contact sheet; no blind slicing. Check case sensitivity on exported builds. Use `res://assets/wheels_in_pixels/` as suggested root only after locating the real folder. Do not modify original PNG files.

- The transcript states 22 cars + 4 bikes, usually 6–8 liveries; verify actual count and variants rather than hardcoding. Use stable vehicle IDs and livery IDs, map to actual imported `Texture2D` resources, build catalog `.tres`/manifest during import (not raw PNG scanning in exported PCK).
- Verify 16-direction layouts per livery (horizontal 16×1 is only a hypothesis in the transcript). Allow per-sheet grid, frame count, direction order clockwise/counterclockwise, zero-angle offset, source frame rectangles, and display offset. Generate one-frame garage thumbnails from the same atlas map. Never assume sheet width / 16 without checking. Use atlas filtering/region clipping to avoid neighbor bleeding.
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
| P0 | Wheels in Pixels ZIP or actual extracted assets and README; pack license | Required to build real cars, tiles, barriers and effects. No shipping art fallback unless authorized. |
| P0 | Local Godot 4.3+ editor binary and matching Windows export templates (if exporting) | Pin version, import and test. No binary supplied here. |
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

Reference algorithm (pseudocode, not copy-paste GDScript):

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

Do not create the full editor UI before the game fundamentals; build common track definitions, loader, validator and track preview utilities in RR-02. Full editor follows completed gameplay as requested. Editor uses one data model with commands; renderer and runtime both consume the same validated schema. Track geometry/metadata changes produce a revision hash for records. Track local transforms consistent across layers, props, gates, path and reference overlay. Save stable atlas/prop keys plus alternative/orientation IDs, not fragile integer IDs alone. Separate terrain, road and decor; map palette keys at build time. Include dimensions/bounds, tile scale, safe reset slots, per-mode compatibility, optional pit direction/area and gate widths. Metadata changes included in history.

- Tools: tile/prop palettes with thumbnails/categories, 1/3/5 brush, eraser (entity or layer-specific), bounded flood fill, path point add/edit/delete/reorder, checkpoint add/edit/delete/reorder and visible direction/width, prop placement/move/rotate, grid preview/manual override, zoom/pan, reference-image load/opacity/scale/position, day/weather/laps/mode metadata. Improvements: drag-to-paint interpolates between visited cells, selection/inspector, clear layer confirmation, unsaved-change prompt, explicit new/load/save/save-as, validation panel and controller-accessible navigation. Reference images are editor-only by default; accept local authorized images with size bounds, do not silently bundle external files.
- History: one command per brush stroke or transaction (old/new diffs, not full huge snapshots). Undo first action correctly, redo and clear redo after new edit, preserve metadata including name/weather/time, cap history baseline 50 commands + memory budget. Loading establishes new baseline or explicit undoable transaction. Ignore mouse/pad navigation over UI, honor event consumption, never paint through menus. Bounded fill requires explicit editable rectangle; use queue head index and refuse over-limit without partially committing. Clear previous nodes immediately from parent before rebuilding (then free deferred); incrementally update where practical.
- Validation: finite numbers, schema version, supported tile/prop IDs/alternatives, coordinate limits, path length >0, sufficient points, no duplicate/zero-length segments, correct closed/open path, exactly one designated start and finish arrangement, ordered gates oriented across route with valid width and safe crossing, path/gates on driveable surfaces, sufficient safe non-overlap grid slots with clearance, valid props/pits/hazards, track bounds and permitted modes. Limit tile count/path/entity counts (initial configurable budget e.g. 100k tiles and 5k props; measure), image size, JSON size and history memory. Bad track can save as **draft** with visible errors but cannot launch or become race-ready. Validate again at runtime. Unknown imported prop is error not silent omission.
- Grid: paired row spacing based on largest racer bounds and track width, no overlap or spawn in walls; starting positions behind start for circuit, behind start/at designated grid staging for open courses, not incorrectly 48 px ahead. Route projection uses track-local. Support variable grid count (source default 8) and show actual slot count. Reverse variant: new track ID, reverse path anchored to start, reorder gate IDs, rotate travel direction, recompute safe grid and pit/hazard rules, swap open start/finish, validate; do not simply reverse path and assume it remains safe. For open route require valid reverse staging; otherwise disable with explanation.
- Test drive launches a frozen track draft snapshot only after validation; return to editor with unsaved/selection state restored and no career changes. Quick race includes shipped and custom tracks. Custom edit/delete does not invalidate old record by overwrite; key by revision. Stock tracks immutable; duplicate into editor to modify.

### 5.7 Presentation, accessibility and performance

- 16-direction sprite: map physical heading to asset frame (angle offset and direction order from manifest); apply shortest residual ±half-step only if enabled, counter root rotation as needed. Attachments/shadow/collision use physical heading, not snapped image. Verify sprite orientation and wheel/bumper/exhaust alignment for each asset. Nearest neighbor texture filtering, crisp atlases and integer scaling where practical; avoid snapping collision positions. Smooth camera with look-ahead, speed zoom, shake clamp/decay, north-up, rotating, speed-zoom, track overview modes, split-screen-specific safe zoom. Reduced motion disables shake/chromatic distortion; no default aggressive blur. HUD isolated from world FX; high contrast labels, readable typography, color + text warnings, safe areas, 16:9 and other resolutions. Controller-first focus navigation, rebinding, deadzones and disconnect handling; keyboard support for every required screen.
- Skid marks pooled world-layer trails, correct coordinate conversion, segmented by surface, fade and cap per vehicle/global; bikes use appropriate wheel markers. Smoke/boost use verified animated sheets, tinted dust and independent trails in world space. Collision sparks and damage smoke optional, pooled, bounded. Surface transitions change SFX and particles. Engine loop RPM from transmission, idle/reverse/shift sound, tire slip by surface, per-player listener strategy and bounded AI voices. `Music` supports menu/race playlists, metadata, shuffle bag with history/no immediate repeat, next/prev, pause preference and empty/missing-track handling. SFX buses Master/Music/SFX (and optional Engine/UI), mute, volume persistence; rumble mapped to the player's assigned device only and stopped on pause/replay/scene exit/disconnect.
- Weather `clear/rain/random` resolved from seeded config; continuous wetness drying/wetting controls grip, tire/puddles/AI and material parameters consistently; explicit time-of-day; no global metadata overwritten by loader. Per-vehicle duplicated shader material or instance parameter where supported; verify paint mask excludes windows/decals/tires, hue/metallic and rain sheen. Do not use reversed-edge `smoothstep` (undefined behavior); replace with `1.0 - smoothstep(low, high, x)`. Compute frame UV from verified atlas region, not hardcoded sheet width. Wet track shader uses world/tile-consistent coordinates, stable patterned wetness, no obvious seams or flicker. Provide quality toggles.
- Desktop renderer default recommendation: Forward+ with HDR 2D when supported; verify on installed GPU/engine. Keep Compatibility low-spec profile with LDR/renderer-appropriate glow and optional no-FX path; HDR 2D unavailable in Compatibility, do not promise identical look. Use `WorldEnvironment` canvas background, appropriate canvas max layer, isolate HUD; HDR is internal, not requiring HDR display. Use headlight/tail/brake/underglow masks, controlled light counts, shadows. Mood presets from source (day, sunset, night, rally/desert as biome overrides) calibrated for readable driving. Optional localized heat haze, cloud/fog overlay and CRT; preserve UI and pixel clarity, no uncontrolled screen texture stacking; combine post-pass or use `BackBufferCopy` between overlapping screen-reading shaders; per-view screen effects in split-screen. Turn off expensive effects first on low quality. Avoid per-frame resource loads and per-racer screen post passes.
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
| RR-07 | Full menu/screen navigation (including player setup and music), local 2-player shared world, replay recording/viewer and results, remaps/disconnect, accessibility. | 03–06 | P1/P2 independent controls/camera/HUD/ranks; replay isolated; all screens usable with pad and keyboard. |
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

**Preserved:** all user-approved features from transcript, Godot 4, pixel-art asset-driven design, 26 intended models, source handling families/parts/events/rivals/achievement names, career & sandbox, editor after gameplay. **Added/corrected:** explicit typed contracts, track schema and safe IO, stock tracks and working selection flow, dealer/inventory, calibrated D–S progression, actual race rules, direction/rotation/physics consistency, device-isolated local play, unified replay snapshots, accessibility, quality fallback and acceptance testing. These are engineering/balance proposals, not additional user quotes. Exact renderer, engine minor version, UI skin, pricing beyond source, track layouts, world scale, performance budgets and final balance are provisional until verified. The referenced GDD and pack contents are not included; do not invent missing requirements or art. No executable code has been tested here. The IDE should complete and verify the fixes during implementation rather than treating snippets as drop-in source.
