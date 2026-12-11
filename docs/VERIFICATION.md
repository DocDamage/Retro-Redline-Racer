# Verification report

## Original kit verification

- Opened the original ZIP, checked CRC, enumerated all paths and inspected the supplied grid README.
- Decoded 224 PNG textures; identified 26 vehicles / 195 liveries / 3,120 nonempty directional cells.
- Inspected default vehicle contact sheets and the road atlas at 16px cell scale; the asset review tool allows correction of proposed front-facing conventions and collision geometry.
- Extracted the original PNGs locally and compared SHA-256 of every extracted image against the source.
- Generated five stock track files, three reverse variants, one lab file, and a deterministic registry.
- Compiled Python source (`python -m compileall -q tools tests`).
- Executed all 11 Python unittest cases with the provided ZIP. Test log below.

## Original kit limitations

The original kit was assembled without Godot. The current Windows implementation has since been imported, tested, rendered and exported with Godot 4.7.1. Use [the acceptance matrix](TEST_MATRIX.md) for current gate status and distinguish scripted driving and controller inputs from hands-on approval. The asset ZIP contained no separate license file, and redistribution permission remains unverified.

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
