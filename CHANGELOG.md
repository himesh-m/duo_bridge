## 0.2.1

- Add-to-app: each Flutter engine now watches its own view instead of the first Flutter view on screen, so apps with several Flutter views get the right fold in each. A cached engine that moves to a new view controller takes the fold with it.

## 0.2.0

- `FoldCompanionLayout`: moves a screen to one side of the fold when half-open and shows a companion on the other, keeping the screen's state; layouts nest, and `FoldCompanionLayout.companionShowing` tells the screen when its companion is beside it.
- `duoSideStrip`: the empty strip on the right of the screen, below the camera, for a vertical tab bar.
- `DuoPopupSide`: dialogs, bottom sheets and menus open on the right half when half-open or open.
- `/duo-setup` Claude Code skill (`skills/duo-setup`): sets the package up in an app and fixes its layout in one command.

## 0.1.0

- First release: `DuoScope`, `FoldSplit`, `DuoDebugOverlay` and the iOS bridge for the iPhone Duo fold region and hinge state.
