# Item Rotator 3D

An [Openplanet](https://openplanet.dev) plugin to rotate and move items already placed in the map editor, on all three axes.

![Item Rotator 3D moving a colonnade in the map editor](docs/screenshot.png)

## Features

- Drag a ring to rotate an item, or an arrow to move it.
- Limit the handles to one axis.
- Snap to a step, or move freely.
- Type exact angles and positions.
- Reset all rotations to 0° in one click, for a placed item or for the item you just copied.
- Works with the editor's undo and redo.

## Compatibility

| Game | Status |
|---|---|
| ManiaPlanet 4 | Supported |
| Trackmania (2020) | Not tested yet |

## Installation

Until a signed version is available from Openplanet's plugin manager, the plugin needs Openplanet's Developer signature mode.

1. Download `ItemRotator3D.op` from the [latest release](https://github.com/Helzinka/openplanet-item-rotator-3d/releases/latest).
2. Copy it to the `Plugins` folder inside your user folder's `Openplanet4` folder.
3. Restart the game.

## Usage

1. Open a map in the editor.
2. Press `H`, then click an item.
3. Drag a ring or an arrow, then release to apply.

| Default key | Action |
|---|---|
| `H` | Pick an item |
| `R` | Rotate |
| `M` | Move |
| `X` / `Y` / `Z` | Use one axis only; press again for all axes |
| `Esc` or right click | Cancel |
| `Alt` | Move the camera while picking |

`Z` is the vertical axis. Keys can be changed in the Openplanet settings.

Save a copy of important maps before editing them.

## Code

| File | Content |
|---|---|
| `Main.as` | Settings and window |
| `View3D.as` | Drawing and picking in the 3D view |
| `Drag.as` | Dragging a ring or an arrow |
| `Input.as` | Keyboard, mouse and editor input pause |
| `PlacedItem.as` | Finding and changing the picked item |
| `Cursor.as` | Rotation of the item about to be placed |
| `Axes.as` | Axes and rotations |
| `Game.as` | Editor access, angles and steps |

The plugin makes no network requests. It only edits the open map and uses Openplanet's own settings.

## License

[MIT](LICENSE)
