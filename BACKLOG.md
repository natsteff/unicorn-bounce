# Unicorn Bounce backlog

## Run scoring and high scores

Design a post-run score for completing the climb and lighting the beacon. Playtest a scoring formula before choosing weights.

- **Time** — Track active play time from the first bounce through beacon ignition, excluding the opening, pauses, and finale.
- **Bounces** — Count actual landings across the run, including retries. Compare the steady route and spring shortcuts so the scoring tradeoff is visible.
- **Sparks acquired** — Consider rewarding distinct pickups. Track total pickups separately to see whether repeated collection after a spark relights would be exploitable.
- **Final spark strength** — Use the live fourth spark's remaining burn time when the beacon is lit.
- **Results** — Show the score breakdown and personal best. Decide how falls and checkpoint retries affect the score during playtesting.

Consider adapting [Seth Happens 2's high-score flow](https://github.com/natsteff/seth-happens-a-new-adventure#progress-and-records), with local-first records, anonymous online synchronization, and separate This Device and Online views. Review its leaderboard validation and controller-friendly name entry before deciding what to reuse.
