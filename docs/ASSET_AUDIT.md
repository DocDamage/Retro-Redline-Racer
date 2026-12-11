# Wheels in Pixels — actual asset audit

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

Run `python tools/asset_studio.py --contact-sheets build/vehicle_review` to regenerate review sheets from the current manifest. They show default liveries in four cardinal poses with frame indices, pivot, collision rectangle, and attachment markers. Open Asset Studio without arguments to inspect alternate liveries and proposed overrides. The sheets record the configured geometry for review. Owner approval is still required.

The supplemental packs add 531 stable IDs and 8,496 generated directions. Top-Down Cars 500+ contributes 522 individual PNGs. The Iconic Cars raster sheet contributes nine crops, including its three motorcycle colors. The importer centers each source silhouette and rotates it into 16 transparent frames with clear cell margins. It retains the source ZIPs, preserves the original Wheels in Pixels catalog entries, and keeps the new collision footprints within the original roster's bounds.

The supplemental importer applies the per-vehicle values saved by Asset Studio in `data/asset_overrides.json`. Regenerate the supplemental packs after saving a heading, direction order, collision size, or axle change. The importer updates the preview thumbnail and recalculates the wheelbase from edited axle positions. A clean regeneration of all 531 cars reproduced the current catalog byte for byte.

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
