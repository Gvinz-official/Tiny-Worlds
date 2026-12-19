# Tiny Worlds — HD pixel art (32 px per tile)

This is the brief for the art overhaul: every world sprite is redrawn at
twice the density, with more detail, and lit by real 2D lights.

## How the engine shows HD art

- Game logic, collision, saves and positions stay in **world units: 16 per
  tile**. Nothing in data or saves changes.
- World art has **2 texels per world unit**: a tile is **32×32 texels**.
  `ArtScale.apply(sprite, texture)` (`scripts/art/art_scale.gd`) shows a
  sprite at scale 0.5 and attaches its normal map.
- The UI keeps its 640×360 layout (3× on a 1920×1080 screen). The camera
  zoom is chosen so a texel is a whole number of screen pixels (2 px at the
  widest zoom on 1080p, 3 px at the default walk zoom).
- `tools/art/normals.py` writes `name_n.png` next to every sprite in
  `characters/`, `creatures/`, `objects/`, `traders/`. It is the last step
  of `build_all.py`. Do not hand-draw normal maps.

## Hard rules for every generator

1. **Same file names, same image sizes as now.** The current PNGs are
   already 2× (nearest-neighbour placeholders). Your new art must have the
   exact width × height of the file it replaces, and the same frame grid.
   Frame counts, rows and anchor points (bottom-centre of a footprint, feet
   row of characters) do not move.
2. **Palette-locked.** Draw through `Canvas` with colour names. For extra
   shades call `palette.register({...})` at the top of your generator with
   names prefixed by your area (`hd_tree_leaf_3`, `hd_fur_warm_2`…). Keep
   to the mood of the base palette (soft, warm, slightly desaturated,
   no pure black or pure white). Full opacity only (alpha 0 or 255).
3. **Light comes from the top-left.** Each material gets a 3–5 tone ramp:
   highlight on top/left edges, mid, shade, deep shade at the bottom/right
   and where things touch the ground.
4. **Outlines:** a 1-texel outline in a dark shade *of the object's own
   colour* (selective outline), never flat black. The bottom/right outline
   is darker than the top/left one. Inner lines only where forms overlap.
5. **Detail that reads at 32 px:** bark lines and knots, leaf clusters with
   lit tops, roof shingles, plank seams and nail dots, stone cracks, fur
   tufts, feather rows, eye highlights. No noise or single-pixel salt; use
   clusters of 2–4 texels. Light dithering is allowed only on large flat
   areas.
6. **Recognisable:** every sprite keeps its silhouette, main colours and
   identity — players must recognise their oak, frog or house.
7. **No soft shadows baked under objects.** The engine draws ground shadows
   from the sun. A thin 1–2 texel contact shade right at the base is fine.
8. Keep generators readable: helpers for repeated shapes, no giant
   functions; a module docstring says what it draws.

## Checking your work

Make a preview sheet with Pillow (enlarged 3× with nearest) in the session
scratchpad and look at it. Compare against the old art in git
(`git show HEAD:assets/sprites/...`) for size and identity. Do not run the
Godot editor import; the integrator imports and tests everything.
