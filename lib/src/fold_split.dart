import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_scope.dart';
import 'package:duo_bridge/src/duo_state.dart';

/// Shows [child] normally. When the device is half-open and the fold crosses
/// this widget, shows [first] and [second] on either side of the fold,
/// leaving the fold area empty.
///
/// [first] is left (book fold) or top (laptop fold); [second] is right or
/// bottom. Sides are physical, independent of text direction, because the
/// fold position is physical.
///
/// Note: switching between [child] and the split rebuilds different subtrees.
/// Keep state (scroll position, form input) in your state management, or give
/// shared widgets a GlobalKey.
class FoldSplit extends StatefulWidget {
  const FoldSplit({
    super.key,
    required this.child,
    required this.first,
    required this.second,
    this.axes = const <FoldAxis>{FoldAxis.vertical, FoldAxis.horizontal},
  });

  final Widget child;
  final Widget first;
  final Widget second;

  /// Fold directions that trigger the split. E.g. `{FoldAxis.horizontal}` to
  /// split only in laptop pose (video on top, controls below).
  final Set<FoldAxis> axes;

  @override
  State<FoldSplit> createState() => _FoldSplitState();
}

class _FoldSplitState extends State<FoldSplit> {
  /// This widget's top-left in Flutter view coordinates. Fold rects arrive in
  /// view coordinates, so we convert them to local ones.
  Offset _origin = Offset.zero;
  bool _measureScheduled = false;

  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted) return;
      final RenderObject? box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final Offset origin = box.localToGlobal(Offset.zero);
      if ((origin - _origin).distance > 0.5) {
        setState(() => _origin = origin);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final DuoRegion? fold = DuoScope.of(context).activeFold;
    if (fold == null || !widget.axes.contains(fold.axis)) {
      return widget.child;
    }

    // Re-check our position after every frame while a fold is active.
    _scheduleMeasure();

    return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
      final Size size = constraints.biggest;
      if (!size.isFinite) return widget.child;

      final FoldSplitExtents? split =
          computeFoldSplit(size, fold.rect.shift(-_origin));
      if (split == null) return widget.child;

      final bool isRow = fold.axis == FoldAxis.vertical;
      final List<Widget> children = <Widget>[
        SizedBox(
          width: isRow ? split.firstExtent : null,
          height: isRow ? null : split.firstExtent,
          child: widget.first,
        ),
        SizedBox(
          width: isRow ? split.gap : null,
          height: isRow ? null : split.gap,
        ),
        Expanded(child: widget.second),
      ];

      return isRow
          ? Row(
              textDirection: TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            );
    });
  }
}

/// Sizes of the two halves for a fold at [localFold] inside [size].
@visibleForTesting
class FoldSplitExtents {
  const FoldSplitExtents(this.firstExtent, this.gap, this.secondExtent);
  final double firstExtent;
  final double gap;
  final double secondExtent;
}

/// Returns null if the fold doesn't cross the widget.
@visibleForTesting
FoldSplitExtents? computeFoldSplit(Size size, Rect localFold) {
  final Rect bounds = Offset.zero & size;
  if (!bounds.overlaps(localFold)) return null;

  final bool vertical = localFold.height >= localFold.width;
  final double extent = vertical ? size.width : size.height;
  final double start =
      (vertical ? localFold.left : localFold.top).clamp(0.0, extent);
  final double end =
      (vertical ? localFold.right : localFold.bottom).clamp(start, extent);

  // Fold at an edge doesn't split anything useful.
  if (start <= 0 || end >= extent) return null;

  return FoldSplitExtents(start, end - start, extent - end);
}
