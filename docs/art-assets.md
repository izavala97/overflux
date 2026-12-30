# Art assets

Open `scenes/kiro.tscn` or `scenes/luma.tscn` to edit each kart. Kiro has a tangerine helmet with short angled ears. Luma has a mint helmet with long upright ears. Select a named part in the scene tree and adjust its transform. Some parts share meshes and materials within a vehicle; use Make Unique before changing just one wheel's mesh. Keep the root at the origin facing negative Z. HUD accents are defined separately in `scripts/circuit.gd`.

Open `scenes/skyline.tscn` to move individual towers with their roofs. `scenes/sunset_quay.tscn` contains the ocean, sun, camera and environment. The road, rails, finish line and pads share a generated triangle mesh. [Edit the centerline](development.md#edit-sunset-quay) rather than the generated mesh. No external model or texture downloads are required. The project still uses the default Godot application icon.
