import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_scope.dart';
import 'package:duo_bridge/src/duo_state.dart';

/// On a half-open or open iPhone Duo, shows dialogs, bottom sheets and menus
/// on the right of the fold (below it in laptop pose) instead of stretched
/// across both halves.
///
/// Flutter's popup routes already keep clear of the screen's display
/// features, so this reports everything left of the fold, and the tab strip
/// on the right edge, as display features.
class DuoPopupSide extends StatelessWidget {
  const DuoPopupSide({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final DuoState duo = DuoScope.of(context);
    final MediaQueryData media = MediaQuery.of(context);
    final Rect screen = Offset.zero & media.size;
    // Open flat, the fold is inactive but still marks the two halves.
    final DuoRegion? fold = duo.activeFold ?? duo.anyFold;
    // Not here when this widget sits in one pane already, beside the fold.
    if (fold == null || !screen.contains(fold.rect.center)) return child;

    final bool book = fold.axis == FoldAxis.vertical;
    final List<Rect> avoid = <Rect>[
      if (book) Rect.fromLTRB(0, 0, fold.rect.right, screen.bottom),
      if (!book) Rect.fromLTRB(0, 0, screen.right, fold.rect.bottom),
      if (book && media.padding.right > 0)
        Rect.fromLTRB(
          screen.right - media.padding.right,
          0,
          screen.right,
          screen.bottom,
        ),
    ];
    return MediaQuery(
      data: media.copyWith(
        displayFeatures: <DisplayFeature>[
          ...media.displayFeatures,
          for (final Rect r in avoid)
            DisplayFeature(
              bounds: r,
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.unknown,
            ),
        ],
      ),
      child: child,
    );
  }
}
