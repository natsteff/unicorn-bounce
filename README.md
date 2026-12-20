# Unicorn Bounce, The Last Lantern

![Unicorn Bounce, The Last Lantern](logo.png)

Carry four sparks up Lantern Village and land on the beacon to relight it.

- **Controller:** Left stick or D-pad to steer, A to start or retry, B to pause.
- **Keyboard:** Left/right or A/D to steer, Enter or Space to start or retry, Escape to pause.
- The ball bounces automatically. Platforms are solid from above. Cyan springs boost the next leap, and cracked platforms crumble after a single bounce.
- Land on the lantern checkpoint to unlock a higher respawn point. Sparks persist when you fall.

## Run the browser build

Serve the `web/` directory over HTTP, for example with `python -m http.server 8000 --directory web` from this project directory. Open `http://localhost:8000/`.

## Export and host

The Godot 4.5.1 project uses the Compatibility renderer. Install the matching export templates and export the **Web** preset to `web/index.html`. The checked-in preset uses a single thread and the full browser viewport.

Publish the contents of `web/` as the root of a GitHub Pages site, including `.nojekyll`. Keep the exported filenames together. Use the resulting Pages URL as the Chromium kiosk launch URL on Batocera.
