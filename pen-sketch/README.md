# Pen Sketch (QField plugin)

A QField app plugin for drawing points, lines and polygons with a pen (or a finger) and saving them as features without opening the attribute form.

Author: motohirooya / License: MIT

日本語: [README_ja.md](README_ja.md)

## Install

In QField, go to Settings → Plugins → "Install plugin from URL", enter this URL and enable the plugin.

`https://github.com/motohirooya/qfield_plugins/releases/latest/download/pen-sketch.zip`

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

## Usage

- The toolbar shows a **menu button** and the **Point** (pin), **Line** (curve), **Polygon** and **Select** (lasso) buttons
- The first time, only the menu button is shown. Press it to open the settings screen (the same items as the common settings); press OK to show the tool buttons (this screen also appears once after updating to v1.7 or later)
- Menu button **tap**: show/hide the tool buttons (triangle at the bottom: ▲ open / ▼ closed). While closed, it shows the icon of the active tool; opening the buttons turns that tool off
- Menu button **long-press**: common settings ("Use a pen", show symbols on type buttons, debug log)
  - Symbols can be read when the output layer is expanded in QField's legend. If every type has a symbol, the type buttons show symbols only and become narrower
  - "Use a pen" on: only the pen draws; fingers move the map (for tablets with a pen)
  - "Use a pen" off (default): you can draw with a finger too (for phones and devices without a pen)
- On small screens such as phones, the tool buttons close automatically when you turn a tool on (so they don't overlap the zoom buttons)
  - When drawing with a finger, draw with one finger and move the map with two fingers. Tap with a finger to place a point
- Tool button **tap**: turn that mode on/off. Pressing another tool switches to it
- Tool button **long-press**: settings for that tool (output layer, type field). Pressing OK turns the tool on
- Point: placed at the first spot the pen touches (only one point even if the pen moves a little)
- Line: saved the moment you lift the pen. The next line you draw becomes a new feature
- Polygon: saved the moment you lift the pen, closing the shape from end to start. A self-intersecting shape is not saved and an error is shown
- Select: selects the features that touch the area you draw around. Edit or delete them with QField's own tools
  - A light touch with the pen clears the selection and closes the list
  - In the settings, choose the target layer: "Output layer (last used Point/Line/Polygon)" or "Choose a layer"
- When a type field is chosen, type buttons appear on the left of the map. The chosen value is written to the feature
- While drawing with a pen, you can move and zoom the map with your fingers as usual

## Requirements

- An output layer must be chosen for each shape (Point: Point / MultiPoint, Line: LineString / MultiLineString, Polygon: Polygon / MultiPolygon)
- The type field is chosen from fields with a "Value Map" (see "Preparing in QGIS"). With "(No type)", only the geometry is saved and no attribute is written
- Other attributes are not entered, so constraints such as required fields must be satisfied by default values
- The output layer, type field and chosen type of each tool are remembered per project
- Hidden layers also appear in the list (below the visible layers, marked "(hidden)"). The plugin does not change layer visibility (turn the layer on in the legend to see what you drew)
- The UI is shown in Japanese when QField's language is Japanese, otherwise in English

## History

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
