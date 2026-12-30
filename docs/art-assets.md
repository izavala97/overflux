# Art assets

## Vehicles

The original [Blender assembly](../art/overflux.blend) contains both karts, a shared wheel, a palm, a balloon and a lighthouse. Open it in Blender 5.3. Use **Solid > Color > Attribute** to see the `Paint` vertex colors. Kiro has an orange fox helmet and a flat rear wing; Luma has a mint rabbit helmet and split fins. The separate `art` folder is ignored by Godot; only the eight small [GLBs](../models) ship with the game.

To edit a part by hand, export a **copy** of the selected mesh at the origin (zero object rotation, especially for the left wheels). Export as glTF Binary with +Y up, active vertex colors, no animations or textures. Keep one mesh per GLB. The shared wheel's rim faces +X and the axle runs along X. The vehicle faces Blender +Y, which becomes Godot -Z. Replace the matching GLB in `models` and let Godot reimport it.

In Godot, [kiro.tscn](../scenes/kiro.tscn) and [luma.tscn](../scenes/luma.tscn) inherit [kart.tscn](../scenes/kart.tscn). Move Body and Pilot under Rig separately. The base owns the four wheel pivots, contact shadow and twin boost jets. [kart.gd](../scripts/kart.gd) spins the wheels, steers the front pair and leans the rig. HUD accents live in `scripts/hud.gd`.

## Rebuild from source

The optional [generator](../art/build_models.py) **overwrites the GLBs**, not the saved Blender assembly. Back up manual model edits first. Run from the project root in a dedicated factory process, not through a shared scene:

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' --background --factory-startup --disable-autoexec -t 2 --python-exit-code 1 --python art\build_models.py
```

On Linux use `blender --background --factory-startup --disable-autoexec -t 2 --python-exit-code 1 --python art/build_models.py`. Append `-- --save-blend` only if creating a new assembly from scratch; the generator refuses to replace an existing `.blend`. No Blender installation is needed to play, export or run CI.

## Sunset Quay

Open `scenes/skyline.tscn` to move individual towers with their roofs. During play their boxes are combined in one MultiMesh. `scenes/sunset_quay.tscn` contains the ocean, sun, camera and environment. [Edit the centerline](development.md#edit-sunset-quay) rather than the generated mesh. `track_mesh.gd` samples each section once for both rails, gate, bend signs and flags. `asphalt.gdshader` paints curbs and stripes in track coordinates. `coast.gd` fits islands outside the racing line and instances palms, lighthouses and balloons. `water.gdshader`, `sky.gdshader` and `towers.gdshader` add ripples, a banded sunset and lit windows without image textures.

## Fonts

Barlow SemiBold and Barlow Condensed ExtraBold Italic are from the [Barlow project](https://github.com/jpt/barlow) via Google Fonts, distributed under the [SIL Open Font License 1.1](../fonts/OFL.txt). The Web preset includes that notice. No third-party vehicle or environment models are used.
