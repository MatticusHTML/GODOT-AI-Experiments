# Poly Haven textures on the main ships

The eight main ships and the Wasp drones use details from these free textures (license CC0, no credit required). They are baked into the ships' own pictures, so the original files are not in the game.

| Texture | By | Used on |
|---|---|---|
| [Blue Metal Plate](https://polyhaven.com/a/blue_metal_plate) | Rob Tuytel | First Place, Hostile Takeover, Swan Song (white and pink paint) |
| [Corrugated Iron 03](https://polyhaven.com/a/corrugated_iron_03) | Charlotte Baglioni | First Place (engine), chrome on the Sterling ships |
| [Green Metal Rust](https://polyhaven.com/a/green_metal_rust) | Rob Tuytel | Redline (red paint), Bubblewing (enamel) |
| [Leather White](https://polyhaven.com/a/leather_white) | Rob Tuytel | seats in the true-size ships, Hostile Takeover (collar and nose) |
| [Metal Plate](https://polyhaven.com/a/metal_plate) | Rob Tuytel | Hostile Takeover (tread plate) |
| [Metal Plate 02](https://polyhaven.com/a/metal_plate_02) | Rob Tuytel | all bare metal and gold |
| [Painted Metal Shutter](https://polyhaven.com/a/painted_metal_shutter) | Dario Barresi, Rico Cilliers, Charlotte Baglioni | true-size ships (cockpit) |
| [Rubber Tiles](https://polyhaven.com/a/rubber_tiles) | Amal Kumar | rubber on Redline, Bitrunner stripes, Bubblewing joints |
| [Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02) | Rob Tuytel | Bubblewing (salt marks), Strikethrough (bare spots) |
| [Rusty Metal 03](https://polyhaven.com/a/rusty_metal_03) | Amal Kumar | Bitrunner (yellow paint) |
| [Weathered Pvc Tank](https://polyhaven.com/a/weathered_pvc_tank) | Amal Kumar | Prototype 9, Wasps, Strikethrough (paint) |
| [Rubberized Track](https://polyhaven.com/a/rubberized_track) | Charlotte Baglioni | First Place true-size ship (floor) |

- Built with `tools/blender/polyhaven/`. `fetch.mjs` downloads the textures again.
- The ships from before are kept as `*_PLAIN.glb`. `Alternate Plays/Play (plain ships).bat` plays with them.
- `rhys_hangar.glb` (Redline, 44 ft) and `blair_hangar.glb` (First Place, 52 ft) are true size, with cockpits their pilots fit in. They are for scenes only and are not used in missions. Turn `Canopy` around X to open it, hide `Ladder` if it is in the way. `scripts/ship_size.gd` holds the true size of every ship.
