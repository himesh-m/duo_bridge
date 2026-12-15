# duo_bridge

iPhone Duo (foldable iPhone) support for Flutter. Flutter doesn't report the fold on iOS yet, so this small native bridge reads the fold and hinge from UIKit and gives you widgets that keep screens, tabs and popups off the fold. When Flutter supports the fold natively, drop the package.

It's public, at [himesh-m/duo_bridge](https://github.com/himesh-m/duo_bridge) and [ihimesh7/duo_bridge](https://github.com/ihimesh7/duo_bridge). Both repos hold the same commits and tags; install from `himesh-m`.

**Guide with screenshots:** https://himesh-m.github.io/duo_bridge/ (source: [`docs/index.html`](docs/index.html))

It also ships a Claude Code skill, **`/duo-setup`**, that adds the package to an app and fixes its layout in one command.

## Set up an app with Claude Code (one command)

Install the skill once per machine:

```bash
git clone --depth 1 https://github.com/himesh-m/duo_bridge.git ~/.claude/duo_bridge && mkdir -p ~/.claude/skills && ln -sfn ~/.claude/duo_bridge/skills/duo-setup ~/.claude/skills/duo-setup
```

Then, in Claude Code, in your Flutter app's folder:

```
/duo-setup          # set up and fix
/duo-setup check    # audit only, changes nothing
```

Claude checks the project, asks you a few questions (branch, what goes beside the main screen, where the tabs go, popups), and only then:

1. adds `duo_bridge` as a git dependency pinned to the latest release tag, runs `pub get` and `pod install`;
2. wraps the app in `DuoScope` and adds the debug overlay;
3. keeps every screen off the fold, shows a companion screen beside the main shell when half-open (and hides its duplicate tab), moves the tabs to the strip below the camera, and opens popups on the right half;
4. checks the iOS project (full-screen flag, launch screen, legacy screen APIs);
5. runs analyze and tests, adds fold widget tests, and checks closed, half-open and open on the iPhone Duo simulator.

It doesn't commit. To update the skill: `git -C ~/.claude/duo_bridge pull`.

## Add it by hand

```yaml
dependencies:
  duo_bridge:
    git:
      url: https://github.com/himesh-m/duo_bridge.git
      ref: v0.2.1
```

```dart
runApp(const DuoScope(child: MyApp()));
```

Build the iOS app with **Xcode 27.1 or later**: the plugin uses iOS 27.1 APIs. They're guarded at runtime, so the deployment target can stay lower, and devices without a fold report `isSupported == false`. Then `cd ios && pod install`.

## API

| API | Use for |
|---|---|
| `DuoScope.of(context).activeFold` | **Layout.** Non-null only while half-open; the rect is in Flutter view coordinates. |
| `FoldCompanionLayout(child:, companion:)` | Moves `child` to one side of the fold when half-open and shows `companion` on the other. Keeps `child`'s state. Gives each pane its own `MediaQuery` size and drops the safe-area inset on its fold side. Nested layouts take over from outer ones. |
| `FoldCompanionLayout.companionShowing(context)` | True inside `child` while the companion is beside it, so you can hide a duplicate. |
| `FoldSplit(first:, second:, child:)` | Lower-level two-pane split around the fold. |
| `duoSideStrip(context)` | The empty strip on the right of the screen below the camera (closed, half-open, open), for a vertical tab bar. Null on other phones. |
| `DuoPopupSide(child:)` | Put in `MaterialApp.builder`: dialogs, sheets and menus open on the right half when half-open or open. |
| `DuoDebugOverlay(enabled:, child:)` | Paints the fold (blue) and camera regions (red) for auditing screens. |
| `state.hingeAngle`, `state.hingeStatus` | **Input and animation only.** Apple says not to drive layout from the hinge. |

## Example and tests

```bash
cd example && flutter run -d "iPhone Duo" --dart-define=DUO_DEBUG=true
flutter test   # in the repo root; fake states through DuoScope(stream:), no device needed
```

## Limitations

- iOS only. Android foldables already work with Flutter's `MediaQuery.displayFeatures`.
- The fold rect can arrive a frame after the hinge changes; layout follows the regions only, as Apple advises.
- Add-to-app: each Flutter engine follows its own view, so several Flutter views (one engine each) and a cached engine reused across screens both work. One engine drawing into several views at once isn't covered; Flutter on iOS doesn't offer that yet.
