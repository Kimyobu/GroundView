# GroundView

Windows drone light show viewer built with Godot 4.8. Open project.godot and press F5. The bundled demo runs without Blender. Import .blend uses Blender 5.3 or 4.5 in the default Windows installation directory.

WASD moves, double Space switches flight, Space ascends, Shift descends, P pauses, I imports and F centers the view.

The viewer reads show.json or demo.json. Each frame stores one [x,y,z,r,g,b] sample per ID in Blender coordinates and linear RGB. Optional flight_area stores full width, depth and height in metres. Samples then use the boundary floor center as their origin. The boundary is sampled once per export.

Build using the Windows Desktop preset and matching export templates. Local show.json is excluded from Git but included in local builds when present.
