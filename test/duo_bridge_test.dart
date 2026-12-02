import 'dart:async';

import 'package:duo_bridge/duo_bridge.dart';
import 'package:duo_bridge/src/fold_split.dart'
    show FoldSplitExtents, computeFoldSplit;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> region(double x, double y, double w, double h,
        {bool active = true}) =>
    <String, Object?>{
      'x': x,
      'y': y,
      'width': w,
      'height': h,
      'active': active
    };

void main() {
  group('DuoState.fromMap', () {
    test('parses hinge and an active book fold', () {
      final DuoState s = DuoState.fromMap(<dynamic, dynamic>{
        'supported': true,
        'hinge': <String, Object>{'angle': 1.5708, 'status': 'partiallyOpen'},
        'divisions': <Map<String, Object?>>[region(455.5, 0, 40, 669)],
        'occlusions': <Map<String, Object?>>[
          region(10, 10, 30, 30, active: false)
        ],
      });
      expect(s.isSupported, isTrue);
      expect(s.hingeStatus, HingeStatus.partiallyOpen);
      expect(s.hingeAngleDegrees!.round(), 90);
      expect(s.isHalfOpen, isTrue);
      expect(s.foldAxis, FoldAxis.vertical);
      expect(s.activeOcclusions, isEmpty);
    });

    test('inactive fold is not active but still reported', () {
      final DuoState s = DuoState.fromMap(<dynamic, dynamic>{
        'supported': true,
        'divisions': <Map<String, Object?>>[
          region(455.5, 0, 40, 669, active: false)
        ],
      });
      expect(s.activeFold, isNull);
      expect(s.anyFold, isNotNull);
      expect(s.hingeStatus, HingeStatus.unknown);
    });

    test('garbage input degrades safely', () {
      final DuoState s =
          DuoState.fromMap(<dynamic, dynamic>{'divisions': 'nope'});
      expect(s.isSupported, isFalse);
      expect(s.divisions, isEmpty);
    });

    test('value equality', () {
      final DuoState a = DuoState.fromMap(<dynamic, dynamic>{
        'supported': true,
        'divisions': <Map<String, Object?>>[region(1, 2, 3, 4)]
      });
      final DuoState b = DuoState.fromMap(<dynamic, dynamic>{
        'supported': true,
        'divisions': <Map<String, Object?>>[region(1, 2, 3, 4)]
      });
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('computeFoldSplit', () {
    test('book fold splits width', () {
      final FoldSplitExtents r = computeFoldSplit(
          const Size(951, 669), const Rect.fromLTWH(455.5, 0, 40, 669))!;
      expect(r.firstExtent, 455.5);
      expect(r.gap, 40);
      expect(r.secondExtent, closeTo(455.5, 0.001));
    });

    test('laptop fold splits height', () {
      final FoldSplitExtents r = computeFoldSplit(
          const Size(669, 951), const Rect.fromLTWH(0, 455.5, 669, 40))!;
      expect(r.firstExtent, 455.5);
      expect(r.gap, 40);
    });

    test('fold outside widget returns null', () {
      expect(
          computeFoldSplit(
              const Size(300, 600), const Rect.fromLTWH(455.5, 0, 40, 669)),
          isNull);
    });
  });

  group('widgets', () {
    Widget app(Stream<DuoState> stream) => DuoScope(
          stream: stream,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: FoldSplit(
              first: Text('first'),
              second: Text('second'),
              child: Text('single'),
            ),
          ),
        );

    testWidgets('shows child when not folded, halves when folded',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(951, 669);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final StreamController<DuoState> controller =
          StreamController<DuoState>();
      addTearDown(controller.close);

      await tester.pumpWidget(app(controller.stream));
      expect(find.text('single'), findsOneWidget);

      controller.add(DuoState.fromMap(<dynamic, dynamic>{
        'supported': true,
        'divisions': <Map<String, Object?>>[region(455.5, 0, 40, 669)],
      }));
      await tester.pumpAndSettle();

      expect(find.text('single'), findsNothing);
      expect(find.text('first'), findsOneWidget);
      expect(find.text('second'), findsOneWidget);
      expect(tester.getTopLeft(find.text('second')).dx,
          greaterThanOrEqualTo(495.5));
    });

    testWidgets('DuoScope.of without scope is unsupported',
        (WidgetTester tester) async {
      late DuoState seen;
      await tester.pumpWidget(Builder(builder: (BuildContext c) {
        seen = DuoScope.of(c);
        return const SizedBox();
      }));
      expect(seen.isSupported, isFalse);
    });
  });
}
