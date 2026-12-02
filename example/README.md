# duo_bridge example

A list/detail screen that shows each iPhone Duo posture. Needs Xcode 27.1+.

```bash
cd example
flutter pub get
flutter run -d "iPhone Duo" --dart-define=DUO_DEBUG=true
```

Closed: list only. Open: list and detail side by side. Half-open: split around the fold; the debug overlay paints the fold blue and camera regions red.
