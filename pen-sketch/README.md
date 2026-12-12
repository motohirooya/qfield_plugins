# Pen Sketch (QField plugin)

A QField app plugin for drawing points, lines and polygons with a pen (or a finger) and saving them as features without opening the attribute form.

Author: motohirooya / License: MIT

Tested on iPad and iPhone.

日本語: [README_ja.md](README_ja.md)

## Preparing in QGIS

Before using the plugin in QField, prepare the output layer in QGIS.

1. **Create a field**
   Add a text field `TYPE` to the output layer to store the type.
2. **Set the symbology**
   Layer Styling → choose "Categorized" and set Value to `TYPE`.
   Edit the symbol, value and legend for each type.
3. **Set a Value Map**
   Layer Properties → Attributes Form → field `TYPE` → Widget Type: "Value Map".
   Edit the values and descriptions. **Use the same values as the categories in step 2.**

![Value Map and categories](images/valuemap_en.png)

- Type buttons show the description; the value is written to the feature.
- When the values match the categories, features are drawn with the symbol of their type.
  With "Show symbols on type buttons" on in the common settings, the buttons show those symbols too.
- A field named `TYPE` is chosen automatically when you choose the layer. Other names can be chosen in the settings.

## Install

In QField, go to Settings → Plugins → "Install plugin from URL", enter this URL and enable the plugin.

`https://raw.githubusercontent.com/motohirooya/qfield_plugins/main/dist/pen-sketch.zip`

## Usage

### 1. First-run settings

Only the menu button is shown on the toolbar. Press it to open the settings screen, choose the two settings below and press OK. The tool buttons then appear.

- **Use a pen**
  - On: only the pen draws; fingers pan and zoom the map (for tablets with a pen)
  - Off (default): you can draw with a finger too. Draw with one finger and move the map with two fingers. Tap with a finger to place a point (for phones and devices without a pen)
- **Show symbols on type buttons**
  - Shows the legend symbols (step 2 of "Preparing in QGIS") on the type buttons
  - Symbols can be read when the output layer is expanded in QField's legend
  - If every type has a symbol, the buttons show symbols only and become narrower

You can change both later in "6. Common settings".

### 2. Buttons

- **Menu button**: tap to show/hide the tool buttons (triangle at the bottom: ▲ open / ▼ closed)
  - While closed, it shows the icon of the active tool. Opening the buttons turns that tool off
  - Long-press to open the common settings
- **Tool buttons**: Point (pin), Line (curve), Polygon, Select (lasso)
  - Tap: turn that tool on/off. Pressing another tool switches to it
  - Long-press: settings for that tool
- On small screens such as phones, the tool buttons close automatically when you turn a tool on (so they don't overlap the zoom buttons)

### 3. Tool settings (output layer and type)

Long-press a tool button to set it up. Pressing OK turns the tool on.
If no output layer has been chosen, this screen opens the first time you press the tool.

- **Output layer** (required): choose a layer that matches the shape
  - Point: Point / MultiPoint, Line: LineString / MultiLineString, Polygon: Polygon / MultiPolygon
  - Hidden layers are listed below the visible ones, marked "(hidden)". The plugin does not change layer visibility, so turn the layer on in the legend to see what you drew
- **Type field**: choose a field with a "Value Map" (see "Preparing in QGIS")
  - A field named `TYPE` is chosen automatically when you choose the layer
  - With "(No type)", only the geometry is saved and no attribute is written
- **Drawing** (Line / Polygon): "Freehand" (default) or "Place vertices"
- Settings are remembered per project and per tool

### 4. Drawing

- When a type field is chosen, type buttons appear on the left of the map. The chosen type is written to the feature
- **Point**: placed where the pen first touches (only one point even if the pen moves a little)
- **Line**: saved the moment you lift the pen. The next line you draw becomes a new feature
- **Polygon**: saved the moment you lift the pen, closing the shape from end to start. A self-intersecting shape is not saved and an error is shown
- **Place vertices** (Drawing setting): each pen tap places a vertex (with "Use a pen" off, a finger tap too; a finger drag moves the map)
  - Once a vertex is placed, the toolbar shows only **Confirm** (✓), **Undo** (↶) and **Discard** (✕). You cannot switch tools while drawing
  - Confirm needs 2 points for a line and 3 for a polygon (gray until then). If the shape cannot be saved (e.g. self-intersection), the vertices are kept
  - Vertices stay when you move the map. They are discarded if QField switches to edit mode
- The attribute form does not open. Other attributes are not entered, so required fields must be satisfied by default values

### 5. Select

- Selects the features that touch the area you draw around. Edit or delete them with QField's own tools
- A light touch with the pen clears the selection and closes the list
- In the settings, choose the target layer: "Output layer (last used Point/Line/Polygon)" or "Choose a layer"

### 6. Common settings

Long-press the menu button to open them. They are remembered on this device.

- **Use a pen**, **Show symbols on type buttons**: same as "1. First-run settings"
- **Reset input method**: go back to the first-run settings screen
- **Debug log**: show the activity log (useful when reporting a problem)

The UI is shown in Japanese when QField's language is Japanese, otherwise in English.

## History

- 2026-12-12 v1.26 opening the Vertex Tuner panel turns the Pen Sketch tool off (so Vertex Tuner's Move works with the pen)
- 2026-12-12 v1.25 while a tool is on, other plugins' toolbar buttons (e.g. Vertex Tuner) can be pressed with the pen
- 2026-12-11 v1.24 "Place vertices" drawing for Line / Polygon, with Confirm / Undo / Discard buttons while drawing (#19)
- 2026-12-11 v1.23 In QField's edit mode, the tool buttons turn gray and the active tool is turned off; pressing one shows "Not available in edit mode" (#16)
- 2026-12-10 v1.22 When QField is in edit mode, show a message and do not add or select features
- 2026-12-10 v1.21 Close the feature list that QField opens on a pen tap (placing a point, or a tap with Line / Polygon) (v1.17–v1.20 were debug attempts)
- 2026-12-10 v1.16 The plugin's buttons (menu and tools) can be tapped and long-pressed with the pen, also while a tool is on (v1.12–v1.15 were debug attempts)
- 2026-12-10 v1.11 The first-run screen shows the same settings as the common settings
- 2026-12-10 v1.10 The menu button shows the closed icon (▼) until the first-run setting is done
- 2026-12-10 v1.9 Expanding the tool buttons with the menu button turns off the active tool (#15)
- 2026-12-09 v1.8 Only the menu button is shown until the first-run setting is done
- 2026-12-09 v1.7 Input method changed to a "Use a pen" checkbox (off by default) (#14)
- 2026-12-09 v1.6 Line icon changed to a curve (#13)
- 2026-12-09 v1.5 Release. Option to show symbols on type buttons (#6); settings description no longer cut off
- 2026-12-09 v1.4 Symbols on/off in common settings; symbol-only narrow buttons when every type has a symbol (debug)
- 2026-12-09 v1.3 Symbols on type buttons, read from the legend (debug)
- 2026-12-09 v1.2 Debug log button only in common settings
- 2026-12-09 v1.1 Select: fixed not being able to select again after clearing; a light pen touch clears the selection
- 2026-12-09 v1.0 Normal release (detailed investigation logs removed; the debug log screen stays in common settings)
- 2026-12-09 v0.20 On phones, the tool buttons close automatically when a tool is turned on (debug)
- 2026-12-09 v0.19 Fixed the plugin manager description disappearing (one sentence in English and Japanese) (debug)
- 2026-12-09 v0.18 Language changes apply immediately; plugin manager description in English + Japanese (debug)
- 2026-12-09 v0.17 English UI (shown when QField's language is not Japanese) (debug)
- 2026-12-09 v0.16 Larger menu button icon (debug)
- 2026-12-09 v0.15 Fixed not being able to place a point with a finger; removed automatic input detection (debug)
- 2026-12-08 v0.14 Fixed not being able to place a point with a finger; larger menu button icon (debug)
- 2026-12-08 v0.13 Fixed pen lines being cut short; first-run settings screen; menu marker moved to the bottom centre (debug)
- 2026-12-08 v0.12 Fixed the pen no longer drawing; dedicated menu button icon (debug)
- 2026-12-08 v0.11 Collapsible menu button and common settings (input method: auto / pen only / finger too) (debug)
- 2026-12-08 v0.10 Compact type buttons (about 2/3 width; long text is cut at the end) (debug)
- 2026-12-08 v0.9 Visible layers listed first; TYPE field (Value Map) set automatically (debug)
- 2026-12-08 v0.8 Pressing OK in the settings turns the tool on (debug)
- 2026-12-08 v0.7 Removed switching layer visibility (debug)
- 2026-12-08 v0.6 Tried listing layers inside collapsed hidden groups (debug)
- 2026-12-08 v0.5 OK turns the tool on; settings remembered per project; hidden layers selectable (debug)
- 2026-12-08 v0.4 Select fixes (stale selection, 0 results with a self-intersecting lasso, a light touch emptying the list) (debug)
- 2026-12-08 v0.3 Polygon mode (self-intersection is an error) (debug)
- 2026-12-08 v0.2 Select mode (debug)
- 2026-12-07 v0.1 First version (with debug log)

## License

MIT License (see LICENSE at the repository root)
