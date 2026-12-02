import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_bridge_channel.dart';
import 'package:duo_bridge/src/duo_state.dart';

/// Put this once above your app (e.g. wrapping MaterialApp) and read
/// the state anywhere with `DuoScope.of(context)`.
class DuoScope extends StatefulWidget {
  const DuoScope({super.key, required this.child, this.stream});

  final Widget child;

  /// Override for tests or previews. Defaults to [DuoBridge.states].
  final Stream<DuoState>? stream;

  /// Current state. Returns [DuoState.unsupported] if there's no scope.
  static DuoState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DuoInherited>()?.state ??
      DuoState.unsupported;

  @override
  State<DuoScope> createState() => _DuoScopeState();
}

class _DuoScopeState extends State<DuoScope> {
  DuoState _state = DuoState.unsupported;
  StreamSubscription<DuoState>? _sub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(DuoScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stream != widget.stream) {
      _sub?.cancel();
      _subscribe();
    }
  }

  void _subscribe() {
    _sub = (widget.stream ?? DuoBridge.states).listen(
      (DuoState s) {
        if (mounted && s != _state) setState(() => _state = s);
      },
      onError: (Object _) {
        // Missing plugin (e.g. tests) or native failure: stay unsupported.
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _DuoInherited(state: _state, child: widget.child);
}

class _DuoInherited extends InheritedWidget {
  const _DuoInherited({required this.state, required super.child});

  final DuoState state;

  @override
  bool updateShouldNotify(_DuoInherited oldWidget) => oldWidget.state != state;
}
