import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Hinge status reported by UIKit's `UIHinge.Status`.
enum HingeStatus { unknown, closed, partiallyOpen, fullyOpen }

/// Direction the fold runs across the screen.
///
/// [vertical]: folded like a book, content sits side by side.
/// [horizontal]: folded like a laptop, content sits above and below.
enum FoldAxis { vertical, horizontal }

/// A reserved region (fold or camera) in Flutter view coordinates
/// (logical pixels, origin at the top-left of the Flutter view).
@immutable
class DuoRegion {
  const DuoRegion({required this.rect, required this.isActive});

  factory DuoRegion.fromMap(Map<dynamic, dynamic> map) {
    double read(String key) => (map[key] as num?)?.toDouble() ?? 0;
    return DuoRegion(
      rect: Rect.fromLTWH(read('x'), read('y'), read('width'), read('height')),
      isActive: map['active'] == true,
    );
  }

  final Rect rect;
  final bool isActive;

  FoldAxis get axis =>
      rect.height >= rect.width ? FoldAxis.vertical : FoldAxis.horizontal;

  @override
  bool operator ==(Object other) =>
      other is DuoRegion && other.rect == rect && other.isActive == isActive;

  @override
  int get hashCode => Object.hash(rect, isActive);

  @override
  String toString() => 'DuoRegion($rect, active: $isActive)';
}

/// Snapshot of iPhone Duo state.
@immutable
class DuoState {
  const DuoState({
    required this.isSupported,
    this.hingeStatus = HingeStatus.unknown,
    this.hingeAngle,
    this.divisions = const <DuoRegion>[],
    this.occlusions = const <DuoRegion>[],
  });

  /// Not an iPhone Duo / not iOS 27.1+ / not iOS at all.
  static const DuoState unsupported = DuoState(isSupported: false);

  factory DuoState.fromMap(Map<dynamic, dynamic> map) {
    final Object? hinge = map['hinge'];
    List<DuoRegion> regions(String key) {
      final Object? raw = map[key];
      if (raw is! List) return const <DuoRegion>[];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(DuoRegion.fromMap)
          .toList(growable: false);
    }

    return DuoState(
      isSupported: map['supported'] == true,
      hingeStatus: hinge is Map
          ? _parseStatus(
              hinge['status'] is String ? hinge['status'] as String : null)
          : HingeStatus.unknown,
      hingeAngle: hinge is Map ? (hinge['angle'] as num?)?.toDouble() : null,
      divisions: regions('divisions'),
      occlusions: regions('occlusions'),
    );
  }

  /// True when running on iOS 27.1+ with the probe attached. This is also
  /// true on regular iPhones running iOS 27.1+; they just report no fold.
  final bool isSupported;

  /// Use for input/animation only. Apple says not to drive layout from the
  /// hinge; use [activeFold] for layout.
  final HingeStatus hingeStatus;

  /// Hinge angle in radians (0 = shut, π = flat), or null if unavailable.
  final double? hingeAngle;

  /// Fold regions, active and inactive.
  final List<DuoRegion> divisions;

  /// Camera / Dynamic Island regions, active and inactive.
  final List<DuoRegion> occlusions;

  double? get hingeAngleDegrees =>
      hingeAngle == null ? null : hingeAngle! * 180 / math.pi;

  /// The fold that currently splits the screen (device half-open), else null.
  DuoRegion? get activeFold {
    for (final DuoRegion d in divisions) {
      if (d.isActive && !d.rect.isEmpty) return d;
    }
    return null;
  }

  /// The fold even while the device is flat. Useful to reserve space ahead
  /// of time so the layout doesn't jump when the user folds the device.
  DuoRegion? get anyFold => divisions.isEmpty ? null : divisions.first;

  bool get isHalfOpen => activeFold != null;

  FoldAxis? get foldAxis => activeFold?.axis;

  List<DuoRegion> get activeOcclusions =>
      occlusions.where((DuoRegion o) => o.isActive).toList(growable: false);

  static HingeStatus _parseStatus(String? raw) => switch (raw) {
        'closed' => HingeStatus.closed,
        'partiallyOpen' => HingeStatus.partiallyOpen,
        'fullyOpen' => HingeStatus.fullyOpen,
        _ => HingeStatus.unknown,
      };

  @override
  bool operator ==(Object other) =>
      other is DuoState &&
      other.isSupported == isSupported &&
      other.hingeStatus == hingeStatus &&
      other.hingeAngle == hingeAngle &&
      listEquals(other.divisions, divisions) &&
      listEquals(other.occlusions, occlusions);

  @override
  int get hashCode => Object.hash(
        isSupported,
        hingeStatus,
        hingeAngle,
        Object.hashAll(divisions),
        Object.hashAll(occlusions),
      );

  @override
  String toString() => 'DuoState(supported: $isSupported, hinge: $hingeStatus '
      '${hingeAngleDegrees?.toStringAsFixed(0)}°, fold: $activeFold)';
}
