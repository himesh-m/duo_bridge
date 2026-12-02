import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_scope.dart';
import 'package:duo_bridge/src/duo_state.dart';

/// The empty strip on the right of an iPhone Duo screen, below the camera
/// housing, in view coordinates: closed, half-open or open. Null elsewhere.
Rect? duoSideStrip(BuildContext context) {
  final DuoState duo = DuoScope.of(context);
  final MediaQueryData media = MediaQuery.of(context);
  final Size size = media.size;
  final double inset = media.padding.right;
  if (inset < 44) return null;
  // The camera housing can be several regions; the strip starts below all of them.
  double? top;
  for (final DuoRegion camera in duo.activeOcclusions) {
    final Rect r = camera.rect;
    if (r.center.dx > size.width - inset && r.bottom < size.height / 2) {
      top = top == null || r.bottom > top ? r.bottom : top;
    }
  }
  if (top == null) return null;
  return Rect.fromLTRB(
    size.width - inset,
    top,
    size.width,
    size.height - media.padding.bottom,
  );
}
