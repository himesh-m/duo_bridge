import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:duo_bridge/src/duo_state.dart';

/// Raw access to the native stream. Most apps should use [DuoScope] instead.
class DuoBridge {
  DuoBridge._();

  static const EventChannel _channel = EventChannel('duo_bridge/state');
  static Stream<DuoState>? _states;

  /// Broadcast stream of [DuoState]. Emits [DuoState.unsupported] once on
  /// non-iOS platforms. Late listeners do not get the last value, so keep a
  /// single listener at the top of the tree ([DuoScope] does this).
  static Stream<DuoState> get states {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return Stream<DuoState>.value(DuoState.unsupported);
    }
    return _states ??= _channel
        .receiveBroadcastStream()
        .map((Object? event) =>
            event is Map ? DuoState.fromMap(event) : DuoState.unsupported)
        .distinct();
  }
}
