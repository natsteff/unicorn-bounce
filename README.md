# Unicorn Bounce, The Last Lantern

![Unicorn Bounce, The Last Lantern](logo.png)

Climb 70 ledges from Lantern Village's street to the beacon above the clouds. Carry four sparks to the summit and land on the beacon to relight it.

- **Controller:** Left stick or D-pad to steer, A to start or retry, B to pause.
- **Keyboard:** Left/right or A/D to steer, Enter or Space to start or retry, Escape to pause.
- **Phone browser:** Tap to start and drag the on-screen thumbstick sideways. Use **Use tilt** to steer by tipping the phone where the browser supports motion sensors. Hold it comfortably still while it calibrates. **Use stick** switches back. Portrait shows more of the same course above the unicorn.
- The ball bounces automatically. Platforms are solid from above. Cyan springs boost the next leap, and cracked platforms crumble after a single bounce.
- Land on a lantern checkpoint to unlock a higher respawn point. Sparks sit near the edges of ledges and persist when you fall. The ball glows at full charge.

## Run the browser build

Serve the `web/` directory over HTTP, for example with `python -m http.server 8000 --directory web` from this project directory. Open `http://localhost:8000/`.

## Export and host

The Godot 4.5.1 project uses the Compatibility renderer. Install the matching export templates and export the **Web** preset to `web/index.html`. The checked-in preset uses a single thread and the full browser viewport.

Publish the contents of `web/` as the root of a GitHub Pages site, including `.nojekyll`. Keep the exported filenames together. Use the resulting Pages URL as the Chromium kiosk launch URL on Batocera.
