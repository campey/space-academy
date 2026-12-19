# Meerkit Space Academy

Short mini-games that teach Kitten Space Agency's mechanics one at a time, in the
style of Duolingo's chess lessons. **MEER**kit = Mobile Education, Exploration and
Rocketry; **KIT** = Knowledge, Instruction and Training.

Godot 4.4 (GDScript). Unit 1 (Orbital basics) is playable: 8 lessons, 40 levels,
a slingshot mini-game, a burn mini-game and a launch-then-burn mini-game. Design: `docs/superpowers/specs/`.

| Map | Slingshot | Naming card | Burn |
| --- | --- | --- | --- |
| ![](docs/screenshots/map.png) | ![](docs/screenshots/slingshot.png) | ![](docs/screenshots/naming-card.png) | ![](docs/screenshots/burn.png) |

**Full run-through:** the playtest bot plays all 12 nodes of v0.1.0 with simulated touch
(4 minutes at 2.5x speed, a chapter per node).

[![Watch the v0.1.0 playtest](docs/screenshots/playtest.png)](https://github.com/campey/space-academy/releases/download/v0.1.0/playtest-v0.1.0.mp4)

## Get it

- **Android:** download the APK from the [latest release](https://github.com/campey/space-academy/releases/tag/v0.1.0)
  (v0.1.0; every version is on the [releases page](https://github.com/campey/space-academy/releases)),
  open it on your phone and allow installing from that source. Each release installs over the last.
- **iPhone and iPad:** [join the TestFlight beta](https://testflight.apple.com/join/ZxJxSyd2). Install Apple's TestFlight app first, then open
  the link on your phone.

## Run it

1. Install Godot 4.4.x, open the project folder, press Play (main scene is `app/main.tscn`).
2. Tests (headless): `./scripts/run_tests.sh` (needs `godot` on your PATH). Uses the
   bundled GUT 9.4.0 in `addons/gut`.
3. Screenshots (dev tool): `xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/screenshot.gd -- <out_dir>`

## Android build

`./scripts/build_android.sh` makes a debug-signed APK (arm64, portrait, no permissions,
min SDK 21) at `builds/meerkit-space-academy-debug.apk`; install it by sideloading.
It needs Godot 4.4.1 plus its export templates, a JDK, the Android SDK and a debug
keystore configured in Godot's Editor Settings. Two things that cost time: the project
must have `textures/vram_compression/import_etc2_astc=true` (Godot reports a blank error
without it), and the package id is `ws.labs.meerkit` (from labs.ws). Releases are built by
GitHub Actions instead (see Releases below), signed with the shared key in `signing/`.
iOS builds go to TestFlight from GitHub Actions too (see iOS and TestFlight).

## Layout

```
core/orbit/      pure two-body maths (OrbitMath)
core/level/      level rules: LevelSim (state, burns, grading), GoalEvaluator
core/lesson/     LessonSession (the semantic-wave sequence), LessonLibrary (load + validate)
core/progress/   ProgressStore (stars, skin, corrupt-save recovery)
minigames/       MiniGame base, SlingshotGame, BurnGame, shared drawing
app/             Main, LessonMap, LessonPlayer, mascot and theme
lessons/unit1/   lesson_01.json ... lesson_07.json (data, not code)
branding/        name, backronym, mascot settings (swappable)
tests/unit/      GUT tests
tools/           dev-only screenshot tool
```

## Art

The meerkit sprites live in `art/meerkit/` (idle, move, action, jump, hit rows; 300x284 px
frames). `core/meerkit_anims.gd` says which frames make each animation, and `app/mascot.gd`
draws them. To regenerate the frames from a new sheet: `python tools/slice_sprites.py
<sheet.jpg>` (needs pillow, numpy, scipy). There is no splash image (the app opens straight onto its own
background colour); the app icon is `icon.png` plus the Android adaptive layers in `art/`.
The unlockable kitten skin still uses drawn art, not sprites.

## The module path

`lessons/unit1/module.json` lists the path: authored lessons in order, with practice, review and
final-challenge nodes between them. Practice, review and the final are generated when opened
from `core/level/level_templates.gd` (a seeded generator that makes varied, story-carrying,
always-solvable levels per skill), so they differ every time. Review picks the skills the
player remembers least (`core/concept_memory.gd`). Skills without a template yet
(circularise) are left out of generated nodes.

## Mission maths and extra credit

Every level has a "Mission maths" panel under the game (`core/mission_maths.gd`,
`app/maths_panel.gd`). It lists the givens (planet radius, μ, target distance or
band), the formula steps, and a flight computer where learners type exact
numbers (speed and angle, or burn seconds and prograde/retrograde). Solving a
level first time with typed numbers counts as **Calculated!** extra credit;
the best count per node is saved and shown in the map preview.

The guidance fades by lesson phase:

- play: the panel opens by itself, shows the answer, and works the maths live
  from the player's current aim ("flat-ground maths says it lands 6.6 km away");
- apply: folded by default; the formulas come with the numbers plugged in,
  but the answer is hidden;
- repack: formulas and givens only.

Lesson 1 starts on flat ground (d = v²·sin2θ/g, early-ballistics style) for
short hops under 9°, seen through a close-up camera. Longer throws compare the
flat guess with the round-planet range formula, so learners see why curvature
matters. Every recipe is checked against the simulator in
`tests/unit/test_mission_maths.gd`.

## Releases

Pushing a version tag builds the Android APK on GitHub Actions and publishes it as a
release (`.github/workflows/android-release.yml`):

```
git tag v0.2.0 && git push origin v0.2.0
```

The version name and code come from the tag (v1.2.3 is name 1.2.3, code 10203). Release
notes come from `docs/releases/<tag>.md` if it exists. APKs are signed with the committed
debug key in `signing/`, so each release installs over the last. To rebuild an existing
tag, or to release without pushing a tag, run "Android release" from the Actions tab and
give it the tag: it creates the tag on the branch you pick if it does not exist yet.

## iOS and TestFlight

An iOS build needs macOS and Apple signing, so it runs in GitHub Actions on a macOS runner:
`.github/workflows/ios-testflight.yml`, started by hand from the Actions tab (Run workflow).
It exports the Xcode project with Godot, archives it with automatic signing, and uploads it to
TestFlight. Bundle ID: `ws.labs.meerkit`. One-time setup on the Apple side:

1. In the Apple Developer account (Afrolabs team), note the **Team ID** (Membership details).
2. In App Store Connect, create an app with bundle ID `ws.labs.meerkit` (register the ID under
   Certificates, Identifiers and Profiles first if it is not offered).
3. In App Store Connect, Users and Access, Integrations: create a **Team API key** with the
   **Admin** role (automatic signing on a build server needs it to create certificates and
   profiles). Download the `.p8` file once; note the Key ID and the Issuer ID.
4. In the GitHub repo, Settings, Secrets and variables, Actions: add `APPLE_TEAM_ID`,
   `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID` and `APP_STORE_CONNECT_API_KEY` (paste the whole `.p8` file).
5. Run the workflow. When it finishes, the build appears in App Store Connect under TestFlight
   after Apple's processing; add testers there and they install with the TestFlight app.

The build number is the workflow run number, so each run uploads a new build. The workflow
has not been run yet: expect the first run to need small fixes.

## Playtesting without a device

There is no Android emulator in the cloud container (no KVM), so `tools/playtest.gd` plays
the real game under a virtual display with injected touch events (taps, slingshot drags,
burn holds, time warp, Android back) through every node, chaining through "Next lesson".
It plays launch-then-burn missions like a person, from the on-screen gauges only. Run:
`xvfb-run -a -s "-screen 0 540x960x24" godot --path . --rendering-driver opengl3 -s tools/playtest.gd -- <out_dir> [seed]`.
It starts from a fresh save, solves the first lesson's target levels through the flight computer, and writes screenshots and `playtest_report.json`. It does not test the Android runtime,
real touch feel, sensors, performance on a phone, the launcher icon or the boot splash.

To get a video of the whole run, `scripts/playtest_video.sh <out_dir> [seed]` records the
same bot with Godot's Movie Maker (30 fps of game time, so it is smooth on a slow machine)
and writes `<out_dir>/playtest.mp4`, with a caption naming the node, level and try, and a
chapter per node (players such as VLC list them for jumping around).

## Adding a lesson

Add `lessons/unitN/lesson_XX.json`. A lesson has an `intro` (mission briefing: title and
body), a `card` (the naming card), a `recap` (title and a list of points) and levels in
the order play, play, apply, apply, repack. The player sees: briefing, play levels,
naming card, apply levels, repack level, recap, then the star screen. Each level needs `goals` and a
`reference` solution. `LessonLibrary` validates the file, and the test suite checks that
every reference solution passes its own goals and earns 3 stars, so an unsolvable level
fails CI. See `docs/superpowers/specs/` for the schema and goal types.

## License

Meerkit Space Academy is free and open source.

- **Code** (and lesson content, scenes, tools and docs): [MIT](LICENSE).
- **Art** (`art/`, `icon.png`, `docs/screenshots/`): [CC BY-SA 4.0](LICENSE-ART.md). Reuse it
  with credit, and share adaptations under the same terms.
- Third party: the [Godot](https://godotengine.org/license) engine and the
  [GUT](addons/gut/LICENSE.md) test framework are MIT.
