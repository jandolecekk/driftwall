# Car model (bring your own)

No car model ships with this repository. Without one, the scenes use a placeholder car built from boxes, which is enough to see the routes, drifts and the finale.

The pages try, in this order:

1. `models/car.glb` (or whatever `model=` / `--model` points to)
2. `models/car/scene.gltf` (an unzipped Sketchfab glTF export: `scene.gltf` + `scene.bin` + `textures/`)
3. `models/car.gltf`

Everything in this folder except this README is git-ignored.

## Getting a model

Any glTF/GLB car works. Use one whose license allows your use and credit the author.

The demo images use [“Bmw M4 F82”](https://sketchfab.com/3d-models/bmw-m4-f82-5d392c37794441d19c65fb1a5acbb19e) by [3D Cars Studio](https://sketchfab.com/3DC_STUDIO) (CC BY 4.0). To use the same one:

1. Sign in to Sketchfab, open the model and choose **Download 3D Model → GLB** (or glTF).
2. Save the `.glb` as `src/models/car.glb` (for glTF, unzip into `src/models/car/`).
3. Run `./preview.sh`. The HUD in the top-left corner reports whether the model and its wheels were found.

## Tuning

| Parameter | Default | Meaning |
|---|---|---|
| `forward` | `-z` | where the nose points in the model's own coordinates: `+x`, `-x`, `+z`, `-z` |
| `badges` | `1` | `0` hides meshes whose material or texture name contains `logo`, `badge` or `emblem` |

The model is rescaled to 4.67 m (`CONFIG.car.lengthM`). Flat "shadow plane" meshes that many exports include are removed. Wheels are found geometrically (four clusters of round meshes at the corners), so they spin and steer without any naming convention. If the HUD says the wheels were not found, the car still drives; only the wheels stay still.
