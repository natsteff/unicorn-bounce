# Unicorn Bounce, The Last Lantern · Mac handoff

- [GitHub source repository](https://github.com/natsteff/unicorn-bounce)
- [Live GitHub Pages game](https://natsteff.github.io/unicorn-bounce/)
- Release covered by this handoff: **0.8.5**
- [Development backlog](BACKLOG.md)

## Start on the Mac

Clone the GitHub repository into the Mac workspace. It contains the full Godot source, imported asset definitions, artwork, sound effects, the Enchanted Climb soundtrack, and the checked-in Web export. The Mac checkout can be the primary working copy. The earlier Windows working copy and its temporary publishing checkout are unnecessary.

```sh
git clone https://github.com/natsteff/unicorn-bounce.git
cd unicorn-bounce
git status -sb
```

Open this cloned folder in Codex and ask it to read `HANDOFF.md` and `BACKLOG.md`. Import `project.godot` with **Godot 4.5.1**, using the Compatibility renderer. Install the matching export templates through Godot's **Editor → Manage Export Templates**. Run the project in Godot for quick checks. For the browser, serve the checked-in or freshly exported `web/` directory:

```sh
python3 -m http.server 8000 --directory web
```

Open [localhost:8000](http://localhost:8000/). Test tilt and Home Screen updates on a real phone using an HTTPS build. A desktop viewport simulation verifies layout and touch events but cannot verify a phone's motion sensor or screen timeout.

## Source map

| Path | Responsibility |
| --- | --- |
| `project.godot`, `game.tscn` | Project settings, stretch behavior, splash, app icon, and main scene |
| `course.gd` | Authored 70-row course, route forks, moving platforms, checkpoints, and spark placement |
| `game.gd` | State machine, physics, camera, controls, Settings and Help, intro and finale |
| `game-audio.gd`, `sfx/` | Sound-effect playback, ambience, and soundtrack mixing |
| `music/enchanted.ogg` | The supplied **Enchanted Climb** backing track, converted from MP3 |
| `web-motion.gd` | Mobile browser motion permission, calibration, and screen wake lock |
| `export_presets.cfg` | Single-threaded Web export, splash text, and Home Screen assets |
| `web/update.js` | Update checks and safe reloads through the existing service-worker scope |
| `THIRD_PARTY_AUDIO.md` | Source links and licenses for the recorded sound effects |

## Current game and controls

The ball bounces automatically. Climb from Lantern Village through the rooftops and clouds, then light the beacon with four sparks. Two-lantern platforms are checkpoints. Fresh sparks burn for **12 seconds**, then relight in their original locations after **4 seconds**. The first three checkpoint tiers can bank one, two, and three sparks. The fourth must still be burning at the beacon. Falling returns the player to the last checkpoint and costs unbanked sparks.

The authored course includes safer paths, spring shortcuts, moving ledges, and crumbling ledges. The camera begins an eased scroll on landing. Keep that behavior in mind when changing platform spacing or spring height.

- **Mobile** — Gear → Steering offers **Thumbstick**, **Arrows**, and **Enable tilt** where browser motion is supported. Arrows are hold controls at the bottom corners. The thumbstick or arrows choice is saved to `user://steering.cfg` on the device and also serves as the fallback when tilt is unavailable. Tilt permission is requested from a native browser button.
- **Desktop and Batocera** — Arrow keys, left stick, or D-pad to steer. **X** opens Settings, **A** opens Help from Settings, and **B** goes back. **F1** opens Help directly. **Y** or **R** while paused restarts from the checkpoint.
- **Audio and visuals** — Enchanted Climb loops during the climb and continues through the finale. The Home Screen icon uses the actual in-game unicorn and ball. The summit beacon ignites before the aurora reveal.

Physical Batocera controller play, the sound mix on phone and TV speakers, and an existing iPhone shortcut's icon refresh still need hands-on checks. The scoring and leaderboard proposal is backlog work. No scoring or online leaderboard is implemented.

## Build and publish

Keep the Web preset single-threaded for the existing browser and Batocera deployment. The version appears in `project.godot`, the loading-splash text in `export_presets.cfg`, `README.md`, and `docs/play-now.svg`. Bump all four for a release. Screenshots and other README content should change only when Nate asks. Keep the stable Pages URL and the manifest's existing `./index.html` launch URL so saved Home Screen icons can continue to load updates.

1. Fetch from GitHub and check local changes. Test the intended edit in Godot and in the browser build.
2. Export the **Web** preset to `web/index.html`. Use Godot's Export menu or this command for the standard Mac installation:

   ```sh
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release Web web/index.html
   ```

3. Check that `web/.nojekyll` and `web/update.js` are present. Commit the source and generated Web export together. GitHub `main` holds the entire project. GitHub Pages serves the root of `gh-pages`, which is the `web/` subtree.
4. From the release commit on local `main`, publish both refs together:

   ```sh
   pages=$(git subtree split --prefix=web) &&
   git push --atomic origin main "${pages}:refs/heads/gh-pages"
   ```

   If the Mac's Git lacks `git subtree`, use a Git distribution that includes it. Authenticate to GitHub on the Mac with an account that can push to this repository.
5. Wait for GitHub Pages, then compare the live game pack with the export. Use a fresh cache-busting query on retries:

   ```sh
   curl -fsSL 'https://natsteff.github.io/unicorn-bounce/index.pck?verify=0.8.5' -o /tmp/unicorn-live.pck
   cmp web/index.pck /tmp/unicorn-live.pck
   ```

   Swap the query to the current version on later releases. Also check that the splash shows the correct version and that the browser enters play. If the service-worker logic changed, verify a new release can load through the existing URL without interrupting a run.
