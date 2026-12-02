import 'dart:async';

import 'package:duo_bridge/duo_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// A closed outer screen: portrait, camera housing at the top of a right-hand strip.
const Rect _camera = Rect.fromLTWH(340, 0, 60, 150);

DuoState _state({
  List<DuoRegion> divisions = const <DuoRegion>[],
  List<DuoRegion> occlusions = const <DuoRegion>[
    DuoRegion(rect: Rect.fromLTWH(355, 20, 30, 30), isActive: true),
    DuoRegion(rect: _camera, isActive: true),
  ],
}) => DuoState(isSupported: true, divisions: divisions, occlusions: occlusions);

void main() {
  late StreamController<DuoState> states;

  setUp(() => states = StreamController<DuoState>());
  tearDown(() => states.close());

  Future<Rect?> stripFor(
    WidgetTester tester, {
    required Size size,
    required EdgeInsets padding,
    required DuoState state,
  }) async {
    Rect? strip;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(size: size, padding: padding),
        child: DuoScope(
          stream: states.stream,
          child: Builder(
            builder: (BuildContext context) {
              strip = duoSideStrip(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    states.add(state);
    await tester.pump();
    await tester.pump();
    return strip;
  }

  testWidgets('the closed screen has a strip below the camera', (
    WidgetTester tester,
  ) async {
    final Rect? strip = await stripFor(
      tester,
      size: const Size(400, 800),
      padding: const EdgeInsets.only(right: 60, bottom: 20),
      state: _state(),
    );
    expect(strip, const Rect.fromLTRB(340, 150, 400, 780));
  });

  testWidgets('an open landscape screen has a strip below the camera', (
    WidgetTester tester,
  ) async {
    final Rect? strip = await stripFor(
      tester,
      size: const Size(800, 400),
      padding: const EdgeInsets.only(right: 60, bottom: 20),
      state: _state(
        occlusions: const <DuoRegion>[
          DuoRegion(rect: Rect.fromLTWH(740, 0, 60, 120), isActive: true),
        ],
      ),
    );
    expect(strip, const Rect.fromLTRB(740, 120, 800, 380));
  });

  testWidgets('a half-open device keeps the strip on the screen edge', (
    WidgetTester tester,
  ) async {
    final Rect? strip = await stripFor(
      tester,
      size: const Size(400, 800),
      padding: const EdgeInsets.only(right: 60),
      state: _state(
        divisions: const <DuoRegion>[
          DuoRegion(rect: Rect.fromLTWH(0, 390, 400, 20), isActive: true),
        ],
      ),
    );
    expect(strip, const Rect.fromLTRB(340, 150, 400, 800));
  });

  testWidgets('a camera halfway down the side leaves no strip', (
    WidgetTester tester,
  ) async {
    final Rect? strip = await stripFor(
      tester,
      size: const Size(800, 400),
      padding: const EdgeInsets.only(right: 60),
      state: _state(
        occlusions: const <DuoRegion>[
          DuoRegion(rect: Rect.fromLTWH(760, 160, 30, 80), isActive: true),
        ],
      ),
    );
    expect(strip, isNull);
  });

  testWidgets('a screen without a side inset has no strip', (
    WidgetTester tester,
  ) async {
    final Rect? strip = await stripFor(
      tester,
      size: const Size(400, 800),
      padding: EdgeInsets.zero,
      state: _state(),
    );
    expect(strip, isNull);
  });
}
