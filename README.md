# GroundView

[Download GroundView Midnight 1.0.0 for Windows x64](https://github.com/Kimyobu/GroundView/releases/download/v1.0.0/GroundView.exe)

Windows drone light show viewer built with Godot 4.8. Open project.godot and press F5. The bundled demo runs without Blender. Import .blend uses Blender 5.3 or 4.5 in the default Windows installation directory.

Open **World** in the upper right to adjust local scene time (00:00–23:59), star density, cloud cover and ambient ground lighting. Time is independent of show playback. Daylight fades the stars out. Reset restores the midnight preset. Press Esc to release the mouse, then click **?** for the controls.

Show data is read and validated on a worker thread. The loading bar reports weighted stages, with frame counts during validation and drone counts while creating lights.

WASD moves, double Space switches flight, Space ascends, Shift descends, P pauses, I imports and F centers the view.

The viewer reads show.json or demo.json. Each frame stores one [x,y,z,r,g,b] sample per ID in Blender coordinates and linear RGB. Optional flight_area stores full width, depth and height in metres. Samples then use the boundary floor center as their origin. The boundary is sampled once per export.

Build using the Windows Desktop preset and matching export templates. The release preset packages demo.json and the Blender exporter. Keep private scenes outside the project. Local show.json stays out of Git and release builds.

## Move the show

Press **G** to pause playback and switch to an independent editing camera. Drag to move the show. Toggle **Tab** for free look or hold the middle mouse button to look around. Use WASD to fly, Q/E to descend or ascend, the wheel to dolly and F to frame the show. Confirm or cancel to return to the original spectator position, direction and playback state. The pivot is the center of the bounding box over all frames.

| Shortcut | Action |
|---|---|
| X, Y, Z | Constrain to a Blender axis. Press the same key again to release. |
| Shift + X, Y, Z | Exclude that axis and move in the other two. |
| Hold Shift / Ctrl | Fine movement / snap to meters. Combine for 0.1 m increments. |
| G then Z then 12.5 then Enter | Raise the whole show by 12.5 meters. Negative distances work too. |
| Left click / Enter | Confirm |
| Right click / Esc | Cancel |
| Ctrl + Z / Ctrl + Shift + Z | Undo / redo a move |
| Alt + G | Restore the original position |
| F | Look at the moved center |

The offset is local to the current preview. Replay keeps it. Importing another show resets it. The plaza, flight boundary and source files stay fixed. A warning indicates that the translated bounds cross the floor or the supplied rectangular flight area at some point in the show.

## Quick start

Clone this repository, open project.godot in Godot 4.8 and press F5. Click to look around and press Esc to release the mouse. Use a trusted .blend with mesh objects in a Drones collection. Import runs Blender in the background with automatic script execution disabled. Only open files you trust.

For the companion Blender workflow see [Formation Toolkit](https://github.com/Kimyobu/FormationToolKit). Preview uses a temporary JSON file. For local development, run export_from_blender.py from the project folder in Blender.

## Checks

Run python checks.py to validate the demo data and export filters. Run godot --headless --path . --quit-after 5 for a startup check. Test importing a second scene and verify that P stops playback while camera controls remain active.
