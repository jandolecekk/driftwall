# Model auta

Sem patří 3D model auta ve formátu glTF/GLB. Stránka `drift.html` zkouší postupně:

1. `models/car.glb`
2. `models/car/scene.gltf` (rozbalený export ze Sketchfabu: `scene.gltf` + `scene.bin` + složka `textures/`)
3. `models/car.gltf`

Když nic nenajde, použije zástupné auto z kvádrů.

## Stažení ze Sketchfabu (zdarma, vyžaduje účet)
1. Otevři libovolný model auta s licencí, která to dovoluje (např. CC BY), a klikni **Download 3D Model → glTF**.
2. Rozbal ZIP a přejmenuj složku na `car`, takže existuje `src/models/car/scene.gltf`.
3. Spusť `./preview.sh`. Když auto míří špatným směrem, přidej `forward=-z` (nebo `+z`, `-x`) do URL, resp. `--forward -z` do `./start.sh`.
4. Zkontroluj licenci modelu (většinou CC BY – pro osobní tapetu stačí).

Kola se točí, pokud mají uzly v modelu v názvu `wheel`, `tire`, `tyre` nebo `rim` (HUD v náhledu vypíše, zda byla nalezena).
