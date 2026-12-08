# driftwall

**An animated 3D night-drift wallpaper that spans all your Mac's displays.**

A car cruises and drifts across a dark rooftop car park, leaves tyre smoke and skid marks, and every now and then pulls up in front of you, flashes its high beams and drives off. One continuous scene covers every display, whatever their sizes and positions.

![Drifting across a portrait and an ultrawide display](docs/drift.gif)

![Finale: the camera dollies in as the car stops on the main display](docs/finale.gif)

<sub>Previews show the whole scene with the display outlines of an example setup (24" portrait + 34" ultrawide); dimmed areas are not on any screen. The car in the demo is a third-party CC BY 4.0 model that is **not included**, see [Credits](#credits).</sub>

## How it works

- **One scene, many crops.** The scene is the union of all your displays in pixels. Each display gets a borderless desktop-level window that renders only its own crop (`camera.setViewOffset`), so the car crosses the bezel without a jump.
- **No sync protocol.** The car's pose is a pure function of wall-clock time and a seed. Windows never talk to each other and still stay in lockstep, and a rendered loop is seamless.
- **Deterministic route.** A seeded "turtle" generator walks in cruise steps (gentle turns) with occasional sharp drift turns. It keeps every waypoint inside the visible display areas, closes the loop with a Catmull-Rom spline and splits it into sub-loops that each end in a finale stop.
- **Simple grip model.** When lateral acceleration exceeds `grip` (in g), the car slides at an angle proportional to the excess, the rear wheels spin, smoke and skid marks appear, and the front wheels counter-steer.
- **Finale.** A time profile s(t) brakes the car on a straight approach, holds it facing the viewer on the main display, flashes the high beams twice and launches again, while the camera dollies from the overview down in front of the bumper.
- **Native host in ~260 lines of Swift.** `tools/driftwall.swift` reads the display layout from CoreGraphics, opens one `WKWebView` per display, serves the ES modules through a custom URL scheme (WebKit blocks module imports over `file://`) and rebuilds the windows when displays change. The same binary renders frames offscreen to PNG, HEVC `.mov` or GIF via `AVAssetWriter` / ImageIO.

Three looks share the same motion:

| Page | Look |
|---|---|
| `src/drift.html` (default) | Minimal: black ground, the car, its lights, smoke and marks. Lightest on the GPU. |
| `src/drift2.html` | Wet rooftop: clear-coat paint, procedural asphalt with puddles, sodium lamps, parapet, rain, headlight cones, optional bloom (`bloom=1`). |
| `src/drift3.html` | Toward photo-real: real night HDRI panoramas as background and reflections, blurred planar reflection masked by the puddles, contact shadow, vignette and grain. |
| `src/scene.html` | The first prototype: a 2D side-view drive-by (SVG). |

## Requirements

- macOS (built and tested on macOS 26 Tahoe, Apple silicon; older versions untested)
- Xcode Command Line Tools for `swiftc` (`xcode-select --install`)
- Nothing else: no network at runtime, no paid APIs, no package manager. three.js is vendored in `src/vendor/`.

## Quick start

```bash
git clone https://github.com/jandolecekk/driftwall.git && cd driftwall
./build.sh                       # compiles tools/driftwall
./preview.sh                     # browser preview of the whole scene with display outlines and HUD
./start.sh                       # live wallpaper on all external displays
./stop.sh
```

Without a car model you get a placeholder car made of boxes. Drop any glTF/GLB car into `src/models/car.glb` for the real thing; see [src/models/README.md](src/models/README.md).

```bash
./start.sh --page drift3.html            # the realistic look
./start.sh --page drift3.html --fps 24   # lighter
./start.sh --include-builtin             # also use the laptop's built-in display
```

## Your display layout

The wallpaper reads the arrangement from macOS (System Settings → Displays) every time it starts and whenever displays change. Any number of displays, any sizes and offsets work. The route stays inside the visible areas, and the finale stops in the middle of the largest display.

```bash
./tools/driftwall layout          # stderr: each display's name, size and position
                                  # stdout: x,y,w,h per display, numbered left to right, e.g.
                                  #   0,0,1080,1920;1080,263,3440,1440
./start.sh --hero 1               # pick the display for the finale (default: the largest)
```

Previews and renders take the same layout:

```bash
./preview.sh "displays=$(./tools/driftwall layout)"
./tools/driftwall snapshot --displays system --t 30 --out out/frame.png
./tools/driftwall render --displays "0,0,2560,1440" --out out/loop.mov
```

Without `displays`, previews and renders use the example layout above (1080×1920 portrait left of a 3440×1440 ultrawide).

## Parameters

Pass them as URL parameters in the preview (`./preview.sh "speed=12&seed=3"`) or as `--name value` to `start.sh` / `driftwall`. Defaults live in the `CONFIG` block at the top of each page.

| Parameter | Default | Meaning |
|---|---|---|
| `speed` | 10 | speed along the route in m/s |
| `grip` | 0.65 | grip limit in g; above it the car drifts (lower = more drifting) |
| `drift` / `maxdrift` | 40 / 32 | drift angle in degrees per 1 g over the limit / maximum angle |
| `waypoints` | 32 | random waypoints per loop (a loop with 4 finales takes about 2–3 min) |
| `seed` | 11 | a different number gives a different route |
| `finale` | 4 | finales per loop, `0` = off |
| `height` / `pitch` / `fov` | 12 / 32 / 42 | camera height (m), downward tilt (°), vertical field of view (°) |
| `bg` | black | `drift.html` only: `black` or `lot` (lit car park) |
| `paint` | babyblue | `drift2`/`drift3`: `babyblue`, `blue`, `white`, `black`, `grey`, `red`, `green` |
| `rain` / `puddles` / `bloom` | 1 / 0.6 / 0 | `drift2`/`drift3`: rain density, share of puddles, bloom strength (`0` = off) |
| `hdri` / `hdrirot` / `reflection` | hansaplatz / 0 / 0.4 | `drift3`: `hansaplatz` or `shanghai_bund`, rotation in radians, reflection strength |
| `model` / `forward` / `badges` | models/car.glb / -z / 1 | car model, its nose direction, `badges=0` hides logo meshes |
| `displays` / `hero` | from macOS | layout `x,y,w,h;…` and finale display (1 = leftmost) |
| `fps` | 30 | frame rate cap |
| `hud` | 1 | `0` hides the HUD in the preview |

## Render a video or GIF

```bash
./tools/driftwall render --page drift3.html --out out/loop.mov --fps 30          # one full seamless loop, HEVC
./tools/driftwall render --page drift3.html --view scene --hud 0 --badges 0 \
  --w 1600 --h 680 --t 20.5 --seconds 11 --fps 10 --gifw 800 --out docs/finale.gif
./tools/driftwall snapshot --t 6.5 --out out/frame.png
```

The `.mov` loops without a seam, so it works as a screensaver, for example with [Aerial](https://github.com/JohnCoates/Aerial) in its *Spanned* mode.

## Start at login

```bash
./install-autostart.sh --page drift3.html    # writes ~/Library/LaunchAgents/io.github.jandolecekk.driftwall.plist
./uninstall-autostart.sh
```

## Performance

Measured live at 30 fps on a 1080×1920 + 3440×1440 setup (Apple silicon), with the 1.9 M-triangle demo model:

| Page | driftwall | WebKit processes (incl. GPU) |
|---|---|---|
| `drift.html` | ~5 % of one core | ~17–23 % of one core |
| `drift3.html` | ~5 % | ~28–44 % (the reflection renders the scene twice) |

Use `--fps 24`, `--reflection 0` or the lighter pages to go easier on the GPU.

## How it was built

Built in an afternoon in September 2026 with [Claude Code](https://claude.com/claude-code), in steps you can follow in the commit history: the 2D drive-by prototype, the 3D drift scene with its native host, the realistic looks, and finally the clean-up for publishing. The first three commits were reconstructed from the files' modification times, as the project lived outside git until then. Code comments are in Czech.

Lessons learned along the way:

- Bloom smears every small bright point (city bokeh) across the whole frame, the car included. Keep the threshold high and the radius small, or skip it.
- An environment map with sharp highlights sparkles on the paint. Blur it before using it for reflections.
- Real HDR lights blow out a mirror reflection. A soft roll-off (`1 - exp(-c)`) in the reflection shader keeps the wet ground readable.
- Wheel pivots must hang off the car's own axis, not the original model nodes, or the wheels spin around the wrong axis.

## Credits

three.js (MIT), Poly Haven HDRIs (CC0), and the demo car “Bmw M4 F82” by [3D Cars Studio](https://sketchfab.com/3DC_STUDIO) (CC BY 4.0, not included). Details in [CREDITS.md](CREDITS.md).

Not affiliated with, endorsed or sponsored by any car manufacturer. Car names and designs belong to their owners.

## License

[MIT](LICENSE) © 2026 Jan Dolecek
