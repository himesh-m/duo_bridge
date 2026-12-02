import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_scope.dart';
import 'package:duo_bridge/src/duo_state.dart';
import 'package:duo_bridge/src/fold_split.dart';

/// Shows [child] full screen. When an iPhone Duo is half-open, moves [child]
/// to one side of the fold and shows [companion] on the other, so nothing
/// (tabs, cards, the nav bar) sits on the fold.
///
/// Layouts can nest: an inner one (say, on the main screen) takes over from
/// the app-wide one while it is on screen.
class FoldCompanionLayout extends StatefulWidget {
  const FoldCompanionLayout({
    super.key,
    required this.child,
    required this.companion,
  });

  final Widget child;
  final Widget companion;

  /// True inside [child] while [companion] is showing beside it.
  static bool companionShowing(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_CompanionShowing>()
          ?.showing ??
      false;

  @override
  State<FoldCompanionLayout> createState() => _FoldCompanionLayoutState();
}

class _FoldCompanionLayoutState extends State<FoldCompanionLayout> {
  // Keeps the main pane's state (tab, scroll position) when the device folds or unfolds.
  final GlobalKey _mainKey = GlobalKey();
  // Inner layouts on screen; while any is, this one stays out of the way.
  final _InnerLayouts _innerLayouts = _InnerLayouts();
  _InnerLayouts? _outer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final _InnerLayouts? outer =
        context
            .dependOnInheritedWidgetOfExactType<_OuterLayout>()
            ?.innerLayouts;
    if (outer != _outer) {
      _release(_outer);
      _outer = outer;
      // After the frame: the outer layout can't rebuild while this one builds.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _outer == outer) outer?.add(1);
      });
    }
  }

  void _release(_InnerLayouts? outer) {
    if (outer == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => outer.add(-1));
  }

  @override
  void dispose() {
    _release(_outer);
    _innerLayouts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget main = _OuterLayout(
      innerLayouts: _innerLayouts,
      child: KeyedSubtree(key: _mainKey, child: widget.child),
    );
    final Widget alone = _CompanionShowing(showing: false, child: main);
    return ValueListenableBuilder<int>(
      valueListenable: _innerLayouts,
      builder: (BuildContext context, int inner, Widget? _) {
        if (inner > 0) return alone;
        final FoldAxis? axis = DuoScope.of(context).foldAxis;
        return FoldSplit(
          first: _Pane(
            awayFromFold: axis,
            first: true,
            child: _CompanionShowing(showing: true, child: main),
          ),
          second: _Pane(
            awayFromFold: axis,
            first: false,
            child: widget.companion,
          ),
          child: alone,
        );
      },
    );
  }
}

/// Gives a pane its own MediaQuery size, so screens that size themselves
/// from MediaQuery fit the pane, and drops the screen's safe-area inset on
/// the fold side, which this pane doesn't touch.
class _Pane extends StatelessWidget {
  const _Pane({
    required this.awayFromFold,
    required this.first,
    required this.child,
  });

  final FoldAxis? awayFromFold;
  final bool first;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool book = awayFromFold == FoldAxis.vertical;
    final bool laptop = awayFromFold == FoldAxis.horizontal;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .removePadding(
                removeLeft: book && !first,
                removeRight: book && first,
                removeTop: laptop && !first,
                removeBottom: laptop && first,
              )
              .removeViewPadding(
                removeLeft: book && !first,
                removeRight: book && first,
                removeTop: laptop && !first,
                removeBottom: laptop && first,
              )
              .copyWith(size: constraints.biggest),
          child: child,
        );
      },
    );
  }
}

class _CompanionShowing extends InheritedWidget {
  const _CompanionShowing({required this.showing, required super.child});

  final bool showing;

  @override
  bool updateShouldNotify(_CompanionShowing oldWidget) =>
      oldWidget.showing != showing;
}

class _OuterLayout extends InheritedWidget {
  const _OuterLayout({required this.innerLayouts, required super.child});

  final _InnerLayouts innerLayouts;

  @override
  bool updateShouldNotify(_OuterLayout oldWidget) =>
      oldWidget.innerLayouts != innerLayouts;
}

class _InnerLayouts extends ValueNotifier<int> {
  _InnerLayouts() : super(0);

  bool _disposed = false;

  // Counts may arrive after the frame this layout was disposed in.
  void add(int delta) {
    if (!_disposed) value += delta;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
