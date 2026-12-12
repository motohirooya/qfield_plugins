# Vertex Tuner (QField plugin)

A QField app plugin that tunes the vertices of the selected lines / polygons. It has three modes.

- Insert: a Bezier curve through every original vertex. Unlike the standard smoothing, the vertices stay where they are; points on the curve are added between them.
- Thin: removes vertices while keeping the shape.
- Edit: move, add and delete vertices (with snapping).

Author: motohirooya / License: MIT

Tested on iPad.

日本語: [README_ja.md](README_ja.md)

## Preparing in QGIS

Nothing special. Make the line / polygon layer (Multi, Z and M are fine) editable in QField.

## Installation

In QField, open Settings → Plugins → "Install plugin from URL", enter the URL below and enable the plugin.

`https://raw.githubusercontent.com/motohirooya/qfield_plugins/main/dist/vertex-tuner.zip`

## Usage

1. **Select features**
   Select features (multi-selection; features of one layer only).
2. **Press the button**
   Press the Vertex Tuner button on the toolbar. A settings panel appears at the bottom and the curve is previewed on the map (resulting line and vertices in blue; while the panel is open, the original line turns translucent gray). You can move the map while the panel is open. Press the button again to close it.
3. **Choose a mode and run**
   Choose the "Insert", "Thin" or "Edit" tab at the top of the panel.

   Insert (Bezier curve through the vertices):
   - Roundness: 0% = keep the original polyline, 100% = standard, 200% = bold (default 150%; too high makes it wavy)
   - Min gap: added points are kept at least this far apart on screen (0-40 px). 0 = off. Original vertices are never removed
   - Divisions: how many pieces between two vertices (2-32)

   Thin (only removes vertices; no curve):
   - Thin: removes vertices within this distance (0-20 px on screen) of the line. The ends are kept. 0 shows the original shape and vertices as they are (to check the source). Useful for hand-drawn lines with many vertices

   Edit (move, add and delete vertices):
   - Choose "Move", "Add" or "Delete". Move: drag a vertex. Add: tap or drag a segment midpoint (hollow square). Delete: tap a vertex (red). Lines keep at least 2 points and polygons at least 3
   - Touching away from the vertices moves the map
   - Vertices at the same spot (polygon start/end, corners shared by selected features) move together; adding to or deleting from a shared edge applies to both features
   - Snap: Off / Visible layers / Same layer. While dragging, the vertex snaps to a vertex within 15 px on screen, otherwise to an edge (an orange circle shows it). "Same layer" includes features that are not selected
   - "↶ Undo" steps back one edit. "Run" saves only the features whose shape changed
   - Switching to Insert or Thin after editing works on the edited shape
   - Opening the panel turns off the Pen Sketch tool (so it does not take the vertex edits)
   - For points only Edit > Move is available (the rest is grayed out)

   Thinning first and then inserting gives a smooth curve through fewer vertices. The preview follows the slider. Press "Run" to rewrite and save the selected features.
4. **Log**
   Long-press the button, or press "Log" in the panel. Useful for bug reports.

Note: running it twice on the same feature treats the added points as vertices, so the point count grows. QField's undo reverts the change.

## History

- 2026-12-12 v2.9.1 points can be moved (Edit > Move only)
- 2026-12-12 v2.9 Move mode becomes Edit: add and delete vertices, snapping (Off / Visible layers / Same layer); the mode switch is now tabs
- 2026-12-12 v2.8 Move mode (drag vertices); opening the panel turns off the Pen Sketch tool; Divisions is a slider
- 2026-12-12 v2.7 fixed the selection color sometimes staying gray
- 2026-12-12 v2.6 "Min gap" option for Insert
- 2026-12-12 v2.5 same panel size in both modes
- 2026-12-12 v2.4 faster preview
- 2026-12-12 v2.3 panel buttons work with a pen
- 2026-12-12 v2.2 lighter preview
- 2026-12-11 v2.1 new icon (sharp line with vertices over a smooth curve)
- 2026-12-11 v2.0 renamed to Vertex Tuner; translucent gray selection during preview; smaller vertex dots
- 2026-12-11 v1.9 preview in blue (to stand out from QField's selection color)
- 2026-12-11 v1.8 preview dots show the resulting vertices in both modes
- 2026-12-11 v1.7 thinning width 0 is back (to view the original shape)
- 2026-12-11 v1.6 separate Insert and Thin modes
- 2026-12-11 v1.5 vertex thinning before curving
- 2026-12-11 v1.4 preview curve in magenta
- 2026-12-11 v1.3 easier roundness slider (responds anywhere on the bar, −/+ buttons)
- 2026-12-11 v1.2 settings moved to a bottom panel with a live preview on the map
- 2026-12-11 v1.1 replaced tension with roundness (0-200%) for bolder curves
- 2026-12-11 v1.0 first release (based on the v0.1 debug build)

## License

MIT License ([LICENSE](../LICENSE))
