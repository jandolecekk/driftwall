# driftwall – notes for coding agents

Animated 3D wallpaper spanning all displays of a Mac. See README.md for what it does; this file is for working on the code.

## Layout
- `src/drift.html`, `src/drift2.html`, `src/drift3.html` – three looks of the same Three.js scene. They share the motion code by copy, not by import: a change to the route, finale or layout handling goes into all three.
- `src/scene.html` – 2D prototype (SVG), kept for history.
- `tools/driftwall.swift` – native host: wallpaper windows, `layout`, `snapshot`, `render` (MOV/GIF). Build with `./build.sh`.
- `src/vendor/` – three.js r170, vendored; do not load anything from a CDN at runtime.
- `src/models/` – user-supplied car model, git-ignored. Never commit a model, a brand logo or third-party photos.

## Rules
- The car pose must stay a pure function of (time, seed, layout). No `Math.random`, no per-window state: every window computes the same pose, which is what keeps displays in sync.
- Every window must receive the same `displays` string; the route depends on it.
- After touching the scene, compare renders before and after: `./tools/driftwall snapshot --page drift.html --t 29 --view full --out a.png` at a few times (cruise, drift, finale) and diff the pixels. The default example layout must keep rendering identically unless the change is meant to alter it.
- Keep the repo brand-neutral: no car brand in names, titles or defaults.
- Personal notes go to `CLAUDE.local.md` (git-ignored).
