# Marketing

`itch/` — everything for the itch.io page: cover, banner, background, logo, screenshots and page text (see `itch/README.md`).

`gifs/` — short loops recorded from the game (640×360, 15 fps):

| File | What it shows |
|---|---|
| `tiny_worlds_bloom.gif` | Plant a flower garden — butterflies, a bee and a ladybug arrive |
| `tiny_worlds_night.gif` | Evening turns to night: lanterns, glowing mushrooms, fireflies |
| `tiny_worlds_rain.gif` | Rain brings frogs and snails, then a rainbow |
| `tiny_worlds_fishing.gif` | Fishing: bite, the reeling minigame, the catch |

Re-record after art changes (needs a display or Xvfb):

```bash
TRAILER_FRAMES=/tmp/frames godot --path . --resolution 1920x1080 --fixed-fps 30 -s tools/marketing/record_trailer.gd
python3 tools/marketing/make_gifs.py /tmp/frames marketing/gifs
```
