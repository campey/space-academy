# Meerkit Space Academy — Design Spec

Working title: **Meerkit Space Academy** (repo: `space-academy`). Earlier working titles: Training Space Kittens, Meerkat Space Academy.
Backronym: **MEER** (Mobile Education, Exploration and Rocketry) + **KIT** (Knowledge, Instruction and Training).
Date: 2026-11-13. Status: draft for review.

## 1. Purpose

A mobile app of short mini-games that teach the key mechanics of Kitten Space
Agency (KSA) one at a time, in the style of Duolingo's chess lessons. KSA is a
large game with a steep learning curve; the app lets a player master one
concept per lesson before moving on.

- **Audience:** the author first, then other KSA players.
- **Success:** a player who has never flown in KSA can finish Unit 1 and
  correctly explain, and apply, prograde/retrograde burns, apoapsis,
  periapsis, circularising and escape velocity.
- **Not a goal:** connecting to or reading data from KSA itself.

## 2. Decisions already made

| Topic | Decision |
| --- | --- |
| Engine / language | Godot 4, GDScript. Chosen because the app is mini-games first; C# and BRUTAL were considered and rejected (BRUTAL is a Windows/Linux Vulkan framework with no mobile target and no renderer). |
| Platforms | Android and iOS from one project. Android is the development target; iOS export needs macOS, Xcode and an Apple developer account. |
| Content scope | A mixed path (orbital mechanics, building/staging, piloting) eventually; **v1 is Unit 1 only**. |
| Teaching method | Semantic waves (Raspberry Pi Foundation framework): every lesson moves concrete → abstract → concrete. |
| Assets and data | Original art and values. Real KSA assets are not used (RocketWerkz permission unknown). |
| Physics values | Real equations on a fictional **toy planet** first; real KSA values later as a data change. |
| Name / mascot | Meerkats are instructor and students (the beginners are "meerkits"); a space kitten is an unlockable skin. Name and mascot are swappable data (see 8). |

## 3. Lesson structure (semantic wave)

Each lesson is 5–6 short levels (about 3 minutes):

1. **Concrete (2 levels):** play with no jargon. The first level is nearly unfailable.
2. **Abstract (1 card):** one line names what the player just saw, with a simple
   visual ("That highest point is the apoapsis."). A fuller explanation is
   available if the player is stuck.
3. **Concrete again (2 levels):** apply the idea to a goal ("get your apoapsis above the line").
4. **Repack (1 level):** the same skill in technical language ("raise apoapsis to 300 km").

Scoring is 1–3 stars; one star unlocks the next lesson. v1 has no hearts,
streaks, timers or notifications.

## 4. Unit 1: Orbital basics (7 lessons)

| # | Lesson | Concept | Control |
| --- | --- | --- | --- |
| 1 | Yeet | Gravity; launch speed and angle give an arc | Slingshot |
| 2 | Higher | More speed means higher apoapsis | Slingshot |
| 3 | Around the world | Sideways speed is why an orbit works | Slingshot |
| 4 | Ellipse | Orbits stretch; periapsis and apoapsis | Slingshot |
| 5 | Prograde and retrograde | Burn direction changes the orbit | Burn |
| 6 | Circularise | Burn at apoapsis to round the orbit | Burn |
| 7 | Escape | Escape velocity | Slingshot |

The slingshot gives an instant launch velocity, which real rockets do not.
Lessons 1–4 and 7 teach the intuition (speed and direction decide the orbit);
lessons 5–6 use continuous burns, which bridge to real KSA flight.

## 5. Architecture

Four layers; dependencies point downward only.

1. **`core/orbit`** — pure GDScript, no scene nodes. Two-body maths: circular
   and escape speed, orbital elements from a position/velocity state
   (apoapsis, periapsis, eccentricity), sampled trajectory points for the
   preview.
2. **`minigames/`** — scenes. v1 has `slingshot` and `burn`. Each receives a
   `LevelConfig` and emits `completed(result)`. Adding a mini-game means
   adding a folder.
3. **`lessons/`** — data files plus a **lesson runner** that plays the wave
   sequence (play, name, apply, repack) and scores stars. Adding a lesson
   means adding data.
4. **`app/`** — shell: lesson map, progress store, settings.

### Directory layout

```
project.godot
core/orbit/            # pure maths + tests
minigames/slingshot/
minigames/burn/
lessons/unit1/         # one data file per lesson
app/                   # map, runner, progress store, settings
branding/              # name, mascot, flavour text (swappable)
tests/
docs/superpowers/specs/
```

### Physics and grading

- **Toy planet (level data):** radius 100 km, gravitational parameter
  μ = 4.0 × 10¹¹ m³/s², no atmosphere. At a launch radius of 120 km, circular
  speed is about 1,826 m/s and escape speed about 2,582 m/s. Planet values
  live in `LevelConfig`, so real KSA values are a later data change.
- **Grading is analytic.** After a launch or burn, apoapsis, periapsis and
  outcome (`crashed`, `orbit`, `escaped`) come from orbital elements via
  vis-viva, not from simulation noise. A bound orbit with periapsis below the
  planet radius counts as `crashed`.
- **The simulation is for visuals and the preview.** A fixed-timestep
  integrator (velocity Verlet) moves the meerkat and draws the preview; it
  does not decide the result.

### `LevelConfig` (data)

Planet (radius, μ), launch radius, allowed controls (slingshot or burn), burn
acceleration (burn levels), goal type and thresholds (for example
`apoapsis_above`, `periapsis_above`, `circular_within`, `escape`), star
thresholds, preview mode (full, fading, off), a `reference_solution` that
should earn 3 stars, and the naming-card text and visual id for the lesson.

### Progress store

A local JSON file under `user://`: schema version, per-lesson best stars and
unlocked flag. No accounts or backend in v1.

## 6. Data flow (per level)

`LevelConfig` → mini-game scene → player input (slingshot pull or burn) →
`core/orbit` computes the launch/burn state → integrator and preview draw it →
result (`apoapsis`, `periapsis`, outcome) → lesson runner checks the goal and
awards stars → progress store saves them.

## 7. Testing

- **Orbit maths** against known answers: circular speed √(μ/r), escape speed
  √(2μ/r), and energy conserved over thousands of integrator steps within a
  tolerance. Run headless with the GUT test framework (version to be confirmed
  against the chosen Godot release in the plan).
- **Reference solutions:** every level carries a reference input worth 3
  stars; one test runs all of them, so unsolvable or broken levels fail CI.
- **Progress store:** save/load round trip; a corrupted file is backed up and
  reset instead of crashing.
- **Data validation:** level and lesson files are validated on load and in
  tests, and an invalid file fails loudly.
- **Manual:** feel and touch controls are checked on a real phone for each lesson.

## 8. Swappable name and mascot

The title, mascot art, instructor name and flavour text live in `branding/` as
data, so renaming or reskinning changes no code. Before publishing, check that "Meerkit" is not already a registered name, check the
MeerKAT facility name (South African Radio Astronomy Observatory) and the use
of "Space" and "Academy" next to Kitten Space Agency's name against RocketWerkz's
fan-project policy.

## 9. Out of scope for v1

Units 2 and 3 (building/staging, piloting), accounts and backend, hearts,
streaks, notifications, in-app purchases, real KSA art and data, and sound
beyond minimal effects.

## 10. Assumptions to verify in the plan

- Current stable Godot 4 release and its Android/iOS export requirements.
- GUT version compatible with that release.
- Touch-input behaviour of the slingshot on small screens (tested on device).

## 11. Implementation notes (what building Unit 1 taught us)

Written after the first build, for review. The code is the source of truth where it
differs from the text above.

**Versions verified:** Godot 4.4.1 and GUT 9.4.0 run the suite headless (77 tests).
Android/iOS export has not been attempted.

**Design changes made while building**

- **Burn levels need eccentric orbits and time warp.** In a nearly round orbit, burning
  10 s early or late barely changes the result (eccentricity under 0.01), so Lesson 6
  would not have taught "burn at the apsis". The circularise levels now start 25–60 s
  before the apsis on orbits with eccentricity of about 0.3, where a 20 s timing error
  roughly quintuples the result. The burn game has a x1/x4/x10 warp (forced to x1 while
  burning).
- **Slingshot windows are wide.** At 300 px of pull for 3,000 m/s, a pixel is about
  10 m/s, so slingshot goals have windows of 100 m/s or more. Fine-tuning belongs to
  the burn lessons.
- **`start.radius`** lets a burn level begin away from the launch radius.
  **`markers`** hides apsis markers (Lesson 1 is only about gravity). A periapsis inside
  the planet is never drawn.
- **Landing angle is computed only for levels with a `land_in_zone` goal**, because it
  needs a numerical flight; everything else is graded analytically.
- **Goal types live in one place** (`GoalEvaluator.FIELDS`); the validator reads it.
- **Lesson stars** are the floor of the average level stars, at least 1 once finished.

**Bugs the tests and screenshots caught (all fixed, each with a regression test)**

- The naming card was never shown: the player read the session's *current* step after
  it had already advanced. Found by the flow test once it asserted the card appears.
- Finishing the last level skipped the summary screen.
- Every screen laid out at zero size because `set_anchors_preset` does not resize
  (`set_anchors_and_offsets_preset` does). Headless tests cannot see this; a rendered
  screenshot did, and a size assertion now guards it.
- Float drift in the burn loop made it run one step too many (1 m/s of extra thrust).

- **Lessons 1 and 2 launch from the surface** (200 m up so the first step clears the ground). The other lessons start 20 km up, because a sideways throw at orbital speed from the ground would graze the planet. The 20 km start was unexplained in the early lessons and looked like floating; players noticed. Altitude goals are measured from the surface in every lesson.
- **Launch angle and a per-level history** (last five launches, with ghost trails) were added after play-testing the gravity lesson; passed orbits keep orbiting for effect.

- **Each lesson opens with a mission briefing and closes with a recap** ("what we learned"), added after play-testing. The briefing sets up the challenge without giving away the answer, so play-first-then-name still holds; the recap spells out the terms and a number or two. Both are required in lesson data and validated.

- **The module screen is a galaxy path**: lessons are stepping stones winding down a scrollable path over a deep-space backdrop (three star layers plus floating planets, a comet, a satellite and so on). Tilting the phone shifts the layers by depth behind the fixed stones. Tap a stone to preview a lesson, then Start. The Android back button leaves a lesson for the map, and each lesson ends with Next lesson or Back to the map. **Tilt is untested on a real device**: it reads `Input.get_gravity()` relative to how the phone is held, so the direction may need flipping.

**Still open**

- Feel and touch have only been checked with scripted input and screenshots, **never on
  a real phone**. Pull sensitivity, flight animation speed and button sizes need a
  real-device pass.
- The lesson prompts and cards are first drafts. They have not been checked for
  accuracy against KSA's own terms and numbers.
- No sound, no haptics, no hearts or streaks (out of scope for v1, as planned).
- Mascot art is code-drawn placeholder art.
- No CI workflow yet; `scripts/run_tests.sh` is the entry point for one.

### Mission maths ("hide the vegetables")

Each level carries a worked recipe built from its own numbers (MissionMaths.recipe),
so a learner can calculate the launch and one-shot it. Support fades with the semantic
wave: play levels show a live calculation and the answer, apply levels show the
substitution without the answer, repack levels show formulas only. Typed launches and
burns go through the same simulator as touch. A first-time pass with typed numbers
is extra credit ("Calculated"), stored per node in the save. Lesson 1 uses a flat-ground
parabola for short hops (under 9° of arc, in a close-up view), then compares flat with
round-planet maths on longer throws: at 20 km the flat answer overshoots by about 12%,
at 66 km by about 40%.

## 12. Curriculum direction (agreed in conversation, not yet built)

**Module shape, borrowed from Duolingo:** intro lessons, then practice that repeats
the ideas with varied numbers, then spaced review towards the end, then a final
challenge. Review picks skills by a half-life model of recall (`ConceptMemory`, built:
each skill has a half-life, recall is 2^(-days/half-life), a pass doubles it and a miss
halves it). Practice and Review nodes, parametric level templates (ranges plus a generator
whose reference solutions are checked automatically) and the Final challenge come next.

**Missions are separate from the vehicle.** A mission is a story plus a goal ("get the
crate", "reach Burrow-1", "snap an orbit selfie"). The same mission is replayed as the
player learns new tools:
1. **Module 1, orbital basics (built):** slingshot launches, and burns to change an orbit.
2. **Adjust after launch:** launch with the slingshot, then use prograde and retrograde
   burns to land in a target band. Needs a two-phase control (slingshot, then burn).
3. **Rockets, fuel and staging:** once fuel and delta-v are understood, replay the
   slingshot missions flying a rocket (thrust, a fuel budget, staging) instead.
4. Practice and spaced review then draw from every module, so skills return inside
   combined missions.

Implications: level data gains controls beyond `slingshot` and `burn` (a slingshot-then-burn
control, then a rocket); a mission becomes data that several controls can run; a fuel and
delta-v model is needed for rockets; skill tags grow with each module; concept memory spans
modules.

**Narrative (built for Unit 1):** every level has a short mission line and, where there is
something to aim at, a marker drawn at the goal (supply crate, base, weather balloon, relay
antenna, flag, selfie spot, satellite, Burrow-1). Markers sit on the surface for landing
zones and on the ring for altitude goals.

**Built since (Duolingo-style module):** `module.json` defines the Unit 1 path
(L1, L2, L3, Practice 1, L4, L5, Practice 2, L6, L7, Review, Final challenge). Practice,
review and the final are generated when opened by `LevelTemplates` (gravity, apoapsis,
orbit, ellipse, escape and burns; each seed is solvable, checked by tests for 60 seeds per
skill), with a mission story and prop on every generated level. Review picks the weakest
skills by `ConceptMemory`. A node unlocks once the one before it has a star. **Not built
yet:** a circularise template (so circularise is left out of practice, review and the
final), the slingshot-then-burn "adjust after launch" control for the final challenge, and
any "review due" cue on the map.

**Built since (adjust after launch):** a `slingshot_burn` control (`LaunchBurnGame`): aim and
launch, then burn (with time warp and a Re-aim button) and let go of a burn button to grade.
Lesson 8, "Adjust after launch", teaches it (generated from the templates by
`tools/make_adjust_lesson.gd`). Templates now cover circularise (start just before an apsis;
timing matters) and adjust (a trim burn onto a tight apoapsis band, or launch to a height and
circularise at the top). Every adjust level is built so the launch alone fails, which a test
checks. The live Highest/Lowest altitude gauge is always shown in the burn games, because it
is the only way to hit a tight band without a guide. The Final challenge draws from all eight
skills. Coasting in the simulation uses bigger steps so generating a node takes about 6 ms.

**Playtesting:** there is no Android emulator available in the cloud container (no KVM; the
emulator refuses arm64 images on an x86 host). `tools/playtest.gd` plays the real game with
injected touch events instead; see the README. It has completed all 12 nodes by touch, but it
does not cover the Android runtime or real-device feel.
