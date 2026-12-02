---
name: duo-setup
description: Sets up iPhone Duo (foldable iPhone) support in a Flutter app with the duo_bridge package from github.com/himesh-m/duo_bridge, then fixes the app's layout so nothing sits on the fold. Use when asked to add iPhone Duo, foldable, fold or hinge support to a Flutter app, to make screens avoid the fold, or when the user types /duo-setup. "/duo-setup check" only audits and changes nothing.
---

Full guide with screenshots: https://himesh-m.github.io/duo_bridge/ (in this repo at `docs/index.html`). Point the user to it in the report.

# duo-setup

One command adds iPhone Duo support to the Flutter app in the current folder: it pulls `duo_bridge` from its repo, wires it in, fixes the layout, verifies, and reports. You ask the user the few questions that need their call **before** changing anything.

`$ARGUMENTS` is empty for a full setup, or `check` for an audit only (steps 1–2, then report what setup would change; edit nothing).

## Rules

- **The package comes from its repo, nothing else.** Add it as a git dependency on `https://github.com/himesh-m/duo_bridge.git`, pinned to a release tag. Never copy its source into the app, never use a `path:` dependency, never vendor or fork it, never use pub.dev or another copy of the repo. If the repo can't be reached, stop and say why (step 1). No workarounds.
- Change nothing until the user has answered step 3.
- Don't commit, push or open a PR unless the user asks. Don't switch branches without their answer.
- Keep edits surgical: don't reformat files you touch beyond your own lines, don't refactor unrelated code. Follow the project's `CLAUDE.md`, lints and existing patterns over anything here.
- Never hand-edit generated files (`*.g.dart`, `*.freezed.dart`, `lib/generated/`, `GeneratedPluginRegistrant.*`).
- Report faithfully: if something failed or was skipped, say so.

## 1. Preflight (read-only)

Run these and keep the results:

```bash
test -f pubspec.yaml && grep -q "sdk: flutter" pubspec.yaml && echo flutter-app
test -d ios && echo has-ios
git status --porcelain && git rev-parse --abbrev-ref HEAD
flutter --version          # use the project's pinned Flutter (fvm/.fvmrc/CI) if it has one
xcodebuild -version        # macOS only
grep -n "platform :ios" ios/Podfile; grep -m1 "IPHONEOS_DEPLOYMENT_TARGET" ios/Runner.xcodeproj/project.pbxproj
git ls-remote --tags https://github.com/himesh-m/duo_bridge.git
```

- Not a Flutter app, or no `ios/` folder: stop and say why (the package is iOS-only; Android foldables already work through Flutter's own `MediaQuery.displayFeatures`).
- `git ls-remote` fails: stop. The repo is public, so it's a network or git problem; show the error and say so. Nothing else.
- Pick the highest `vX.Y.Z` tag from `ls-remote`. That's the `ref` you pin.
- Xcode older than 27.1: the plugin uses iOS 27.1 APIs, so the iOS app **won't build** with it. Note it for step 3.
- iOS deployment target below 15.0 (Podfile `platform :ios` missing or lower, or `IPHONEOS_DEPLOYMENT_TARGET` lower): the plugin's pod needs iOS 15, and Xcode 27 only builds pods for 15.0+. Note it for step 3.
- Record the baseline: `flutter analyze 2>&1 | tail -1` (issue count) and `flutter test` (pass/fail). Later you compare against this, so issues that were already there aren't blamed on you.

## 2. Survey the app (read-only)

Find, with file and line:

1. **Entry point**: the `runApp(...)` call(s), including flavor entrypoints.
2. **App widget**: `MaterialApp`, `MaterialApp.router`, `CupertinoApp`, or `GetMaterialApp`, and whether it already has a `builder:`.
3. **Main shell**: the logged-in screen with the bottom navigation (`bottomNavigationBar`, `NavigationBar`, `BottomNavigationBar`, `CupertinoTabScaffold`, or a custom bar), and how its tab index is held (bloc, cubit, provider, `setState`).
4. **A good second pane** for the shell when half-open: a self-contained feed or list screen (news, activity, chat list, notifications) that the shell also shows somewhere as a tab. Note where else it appears; you'll hide that copy when it's beside the shell.
5. **Pre-login screens**: splash, onboarding, welcome, sign-in. How the app decides between them and the shell.
6. **Popups**: count `showDialog`, `showModalBottomSheet`, `showCupertinoModalPopup`, `PopupMenuButton`; note full-page overlays drawn in a `Stack` instead of a route (those aren't popups).
7. **iOS project**: in `ios/Runner/Info.plist` check `UILaunchStoryboardName` is set, `UIRequiresFullScreen` is absent or false, and `UISupportedInterfaceOrientations~ipad` lists all four; check whether `UIApplicationSceneManifest` is present. In `ios/Runner/*.swift` and `*.m` grep for legacy shared-state APIs: `UIScreen.main`, `UIApplication.shared.keyWindow`, `.windows.first`, `statusBarOrientation`, `UIDevice.current.orientation` used for layout, `userInterfaceIdiom` used for layout.
8. Any existing `duo_bridge` or fold code (re-runs must be idempotent: skip what's already done, fix what's half done).

For `check`, stop here and report: what's ready, what setup would change (files), the blockers, and the questions step 3 would ask.

## 3. Ask before changing anything

Use **one** `AskUserQuestion` call (at most 4 questions; put your recommendation first and mark it "(Recommended)"). Ask only what applies:

- **Branch**, if the tree is dirty or HEAD is a release branch (`main`, `master`, `staging`, `release/*`): "Create `feat/iphone-duo` from here", "Work on the current branch", "Stop so I can commit first".
- **Xcode < 27.1**: "Set up anyway (iOS builds need Xcode 27.1+ later)" or "Stop".
- **iOS deployment target < 15.0**: "Raise it to iOS 15.0 (drops iOS 13–14 devices)" or "Stop". Say which iOS versions they'd stop supporting.
- **Second pane when half-open**: the candidate from survey item 4 (name the screen), "App name/logo panel", "None: just keep the shell off the fold".
- **Tabs**: "Move the bottom tabs to the empty strip on the right, below the camera (closed, half-open and open)" or "Keep the tabs at the bottom".
- **Popups**: "Show dialogs and sheets on the right half when half-open or open" or "Leave popups as they are".
- **Info.plist**, only if `UIRequiresFullScreen` is true: "Remove it (needed for the open Duo screen)" or "Keep it".

Don't ask about things with an obvious default (debug overlay flag, test placement, pinning the tag). If the user declines something, leave it out and say so in the report.

## 4. Set up

1. **Dependency** in `pubspec.yaml`, next to the other dependencies, with a one-line comment:

   ```yaml
   # iPhone Duo fold and hinge (iOS only).
   duo_bridge:
     git:
       url: https://github.com/himesh-m/duo_bridge.git
       ref: vX.Y.Z   # highest tag from step 1
   ```

   Then `flutter pub get`. If it fails to fetch the repo, stop as in step 1.

   **iOS 15** (if the target was lower and the user agreed): in `ios/Podfile` set `platform :ios, '15.0'`, and inside `post_install`'s `installer.pods_project.targets.each` loop, after `flutter_additional_ios_build_settings(target)`, add:

   ```ruby
   target.build_configurations.each do |config|
     config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
   end
   ```

   and set every `IPHONEOS_DEPLOYMENT_TARGET` in `ios/Runner.xcodeproj/project.pbxproj` to `15.0`. Then let `flutter build ios` (step 6) run `pod install`; only `duo_bridge` and target lines should change in `Podfile.lock`. Don't run `pod install` by hand on a project Flutter hasn't built yet: its xcconfig includes don't exist then.

2. **Scope**: wrap the app widget once, at `runApp`, so every route (and the `MaterialApp` builder) can read the fold. Do it in every entrypoint:

   ```dart
   runApp(const DuoScope(child: MyApp()));
   ```

   Keep the original nesting otherwise (if `runApp` gets a `MultiProvider(child: MyApp())`, wrap the outermost widget).

3. **App builder**: in `MaterialApp` / `MaterialApp.router` `builder:` (compose with any existing builder: theirs stays innermost around `child`):

   ```dart
   builder: (BuildContext context, Widget? child) => DuoDebugOverlay(
     enabled: _showDuoFold,
     child: FoldCompanionLayout(
       companion: const FoldBrandPane(), // or omit FoldCompanionLayout if the user chose "None" and has no pre-login screens
       child: DuoPopupSide(child: child ?? const SizedBox.shrink()), // only if popups = yes
     ),
   ),
   ```

   With, at the bottom of that file:

   ```dart
   // Paints the fold in debug runs started with --dart-define=DUO_DEBUG=true.
   const bool _showDuoFold = kDebugMode && bool.fromEnvironment('DUO_DEBUG');
   ```

   `FoldBrandPane` is a small widget you create in the app's shared widgets folder: a `Scaffold` with the app's title or logo centered, using the app's theme and existing title widget. It's what pre-login screens show beside them when half-open. This app-level layout steps aside on its own whenever an inner `FoldCompanionLayout` (the shell's) is on screen.

## 5. Fix the layout

**Main shell (half-open).** Wrap the shell's `build` in a `FoldCompanionLayout` so the whole shell (header, tabs, nav bar) moves to one side of the fold and the chosen screen fills the other:

```dart
@override
Widget build(BuildContext context) {
  return FoldCompanionLayout(
    // Own Scaffold: text fields in the pane need a Material ancestor.
    companion: const Scaffold(body: SafeArea(child: NewsScreen())),
    child: Builder(builder: _buildShell), // the old build body, moved unchanged
  );
}
```

- Move the old `build` body into `_buildShell(BuildContext context)` unchanged, so it reads `MediaQuery` inside the pane (each pane gets its own size and drops the safe-area inset on its fold side).
- The layout keeps the shell's state (selected tab, scroll) across fold changes with a `GlobalKey`. Don't add another.
- The companion must work outside the shell's providers only if it's above them; build it where the providers it needs are in scope (normally they're app-wide).

**One copy of the second-pane screen.** Wherever the shell also shows that screen (a tab inside a tab bar, a menu entry), hide it while it's beside the shell:

```dart
final bool beside = FoldCompanionLayout.companionShowing(context);
```

For a `TabBar` with a `TabController`: rebuild the controller in `didChangeDependencies` when the tab count changes, keep the selected tab by name (fall back to the first), and dispose the old controller in a post-frame callback (the `TabBar` still listens to it during that frame). Map any incoming tab index through the tab name.

**Tabs on the right (if chosen).** In the shell's `build` (screen level, outside the `FoldCompanionLayout`):

```dart
final Rect? strip = duoSideStrip(context); // null on other phones: tabs stay at the bottom
return Stack(
  children: <Widget>[
    FoldCompanionLayout(...),
    if (strip != null)
      Positioned.fromRect(
        rect: strip,
        child: Material(
          type: MaterialType.transparency, // labels outside any Scaffold
          child: AppNavBar(vertical: true, ...),
        ),
      ),
  ],
);
```

- Store `strip` in a field so `_buildShell` can drop `bottomNavigationBar` (pass `null`) when it's non-null.
- Give the app's own nav bar a `vertical` option: same items, same selection state and tap handler, laid out top to bottom (`Flex` with `direction: vertical ? Axis.vertical : Axis.horizontal`; center each item when vertical). Don't build a second nav bar.
- Hide the rail while a full-page overlay drawn in a `Stack` is showing, so the overlay covers it.
- Always keep the `Stack` (with the rail conditional) so the subtree shape doesn't change when the device folds.
- Bottom bars that keep side insets *inside* their container leave their items bunched left on wide screens: move the `SafeArea(left/right)` outside the bar's container so the whole bar lines up with the content.

**Popups.** `DuoPopupSide` (step 4) already puts every `showDialog`, `showModalBottomSheet` and popup menu on the right half when half-open or open, and keeps them off the tab strip. Nothing per call site. Full-page overlays drawn in a `Stack` aren't routes; leave them unless the user asks.

**iOS project.** If the user agreed, remove `UIRequiresFullScreen`. Replace legacy APIs found in survey item 7 with scene-based ones (the view's `window?.windowScene`, `traitCollection`, `view.safeAreaInsets`). If an `app-resizability` or `uikit-app-modernization` skill is listed in this session, follow it for these.

## 6. Verify

1. `flutter analyze`: no new issues compared with the step 1 count; clean on every file you created or changed.
2. `flutter test`: still passing. Add widget tests under `test/` (mirroring `lib/`) that drive `DuoScope(stream: controller.stream)` with fake `DuoState`s on an 800×600 surface: book fold `Rect.fromLTWH(390, 0, 20, 600)`, laptop fold `Rect.fromLTWH(0, 290, 800, 20)`. Assert with geometry (`tester.getRect`), not text: the shell is left of the fold and the companion right of it, the hidden duplicate tab, state kept across fold/unfold, and `tester.takeException()` is null.
3. On macOS with Xcode 27.1+: `flutter build ios --simulator --debug --dart-define=DUO_DEBUG=true`. Then `git status` and revert any `AppDelegate.swift`/`Info.plist` edits Flutter's iOS auto-migration made that you didn't intend.
4. If an "iPhone Duo" simulator exists and a simulator tool is available: launch the build and screenshot **closed**, **half-open (~110°)** and **open**, with the overlay on (blue = fold, red = camera). Check: nothing but background on the fold; no content in the camera region; tabs where chosen; a dialog on the right half when open. Put the hinge back to closed. Reach the logged-in shell only through flows that need no credentials (guest mode, a test build); never type a real password.

## 7. Report

Start with the result in one line (branch, and "nothing committed"). Then short bullets: the dependency and tag; files changed and why; the user's choices; checks run with results (analyze delta, tests, simulator postures, screenshots); and what's left: Xcode 27.1+ needed to build, screens not covered, anything declined or skipped. Offer to commit; don't commit unasked.
