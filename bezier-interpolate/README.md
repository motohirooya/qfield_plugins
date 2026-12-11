# Bezier Interpolate (QField plugin)

A QField app plugin that replaces the selected lines / polygons with a Bezier curve passing through every original vertex. Unlike the standard smoothing, the vertices stay where they are; points on the curve are added between them.

Author: motohirooya / License: MIT

Under development (debug build). Not yet tested on a device.

日本語: [README_ja.md](README_ja.md)

## Preparing in QGIS

Nothing special. Make the line / polygon layer (Multi, Z and M are fine) editable in QField.

## Installation

In QField, open Settings → Plugins → "Install plugin from URL" and enter the URL of the zip.

## Usage

1. **Select features**
   Tap a feature. For several features, long-press to turn on multi-selection (features of one layer only).
2. **Press the button**
   Press the Bezier button on the toolbar to open the settings.
3. **Set and run**
   - Tension: 0 = smooth, 1 = keep the original polyline
   - Divisions per segment: how many pieces between two vertices
   - Test only: write the results to the log without saving
   Press "Run" to rewrite and save the selected features.
4. **Log**
   Long-press the button, or press "Log" in the settings. Use "Copy all" for bug reports.

Note: running it twice on the same feature treats the added points as vertices, so the point count grows. QField's undo does not revert it.

## History

- 2026-12-11 v0.1 (debug build) first version

## License

MIT License ([LICENSE](../LICENSE))
