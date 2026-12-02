import 'dart:async';

import 'package:duo_bridge/duo_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const Key _mainKey = Key('main');
const Key _companionKey = Key('companion');

// 800x600 test surface; a 20 pt wide book fold in the middle, or a laptop fold.
const Rect _bookFold = Rect.fromLTWH(390, 0, 20, 600);
const Rect _laptopFold = Rect.fromLTWH(0, 290, 800, 20);

DuoState _halfOpen(Rect fold) => DuoState(
  isSupported: true,
  hingeStatus: HingeStatus.partiallyOpen,
  divisions: <DuoRegion>[DuoRegion(rect: fold, isActive: true)],
);

const DuoState _flat = DuoState(
  isSupported: true,
  hingeStatus: HingeStatus.fullyOpen,
);

void main() {
  late StreamController<DuoState> states;

  setUp(() => states = StreamController<DuoState>());
  tearDown(() => states.close());

  Future<void> pumpLayout(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DuoScope(
          stream: states.stream,
          child: const FoldCompanionLayout(
            companion: SizedBox.expand(key: _companionKey),
            child: _Counter(key: _mainKey),
          ),
        ),
      ),
    );
  }

  Future<void> emit(WidgetTester tester, DuoState state) async {
    states.add(state);
    await tester.pump();
    // FoldSplit measures its own position after the first split frame.
    await tester.pump();
  }

  testWidgets(
    'without a fold the app fills the screen and no companion shows',
    (WidgetTester tester) async {
      await pumpLayout(tester);
      await emit(tester, _flat);

      expect(
        tester.getRect(find.byKey(_mainKey)),
        const Rect.fromLTWH(0, 0, 800, 600),
      );
      expect(find.byKey(_companionKey), findsNothing);
    },
  );

  testWidgets(
    'a book fold puts the app on the left and the companion on the right',
    (WidgetTester tester) async {
      await pumpLayout(tester);
      await emit(tester, _halfOpen(_bookFold));

      final Rect main = tester.getRect(find.byKey(_mainKey));
      final Rect companion = tester.getRect(find.byKey(_companionKey));
      expect(main, const Rect.fromLTRB(0, 0, 390, 600));
      expect(companion, const Rect.fromLTRB(410, 0, 800, 600));
      expect(
        main.overlaps(_bookFold),
        isFalse,
        reason: 'nothing of the app may sit on the fold',
      );
      expect(companion.overlaps(_bookFold), isFalse);
    },
  );

  testWidgets('a laptop fold puts the app on top and the companion below', (
    WidgetTester tester,
  ) async {
    await pumpLayout(tester);
    await emit(tester, _halfOpen(_laptopFold));

    expect(
      tester.getRect(find.byKey(_mainKey)),
      const Rect.fromLTRB(0, 0, 800, 290),
    );
    expect(
      tester.getRect(find.byKey(_companionKey)),
      const Rect.fromLTRB(0, 310, 800, 600),
    );
  });

  testWidgets(
    'screens that size themselves from MediaQuery get the pane size',
    (WidgetTester tester) async {
      await pumpLayout(tester);
      await emit(tester, _halfOpen(_bookFold));

      final BuildContext context = tester.element(find.byKey(_mainKey));
      expect(MediaQuery.of(context).size, const Size(390, 600));
    },
  );

  testWidgets('the app keeps its state when the device folds and unfolds', (
    WidgetTester tester,
  ) async {
    await pumpLayout(tester);
    await emit(tester, _flat);
    await tester.tap(find.byKey(_mainKey));
    await tester.pump();

    await emit(tester, _halfOpen(_bookFold));
    await emit(tester, _flat);

    expect(
      tester.state<_CounterState>(find.byKey(_mainKey)).taps,
      1,
      reason: 'the main pane is reparented, not rebuilt from scratch',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('each pane drops the safe-area inset on its fold side', (
    WidgetTester tester,
  ) async {
    tester.view.padding = const FakeViewPadding(left: 90, right: 180);
    addTearDown(tester.view.resetPadding);
    await pumpLayout(tester);
    await emit(tester, _halfOpen(_bookFold));

    final EdgeInsets main =
        MediaQuery.of(tester.element(find.byKey(_mainKey))).padding;
    final EdgeInsets companion =
        MediaQuery.of(tester.element(find.byKey(_companionKey))).padding;
    expect(main.left, 30);
    expect(main.right, 0, reason: 'the app pane ends at the fold');
    expect(companion.left, 0, reason: 'the companion starts at the fold');
    expect(companion.right, 60);
  });

  testWidgets('the app knows when the companion shows beside it', (
    WidgetTester tester,
  ) async {
    await pumpLayout(tester);
    await emit(tester, _flat);
    bool showing() => FoldCompanionLayout.companionShowing(
      tester.element(find.byKey(_mainKey)),
    );
    expect(showing(), isFalse);

    await emit(tester, _halfOpen(_bookFold));
    expect(showing(), isTrue);
  });

  testWidgets('an inner layout takes over from the app-wide one', (
    WidgetTester tester,
  ) async {
    const Key outerCompanion = Key('outer-companion');
    final ValueNotifier<bool> inner = ValueNotifier<bool>(false);
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: DuoScope(
          stream: states.stream,
          child: FoldCompanionLayout(
            companion: const SizedBox.expand(key: outerCompanion),
            child: ValueListenableBuilder<bool>(
              valueListenable: inner,
              builder:
                  (BuildContext context, bool on, Widget? _) =>
                      on
                          ? const FoldCompanionLayout(
                            companion: SizedBox.expand(key: _companionKey),
                            child: _Counter(key: _mainKey),
                          )
                          : const _Counter(),
            ),
          ),
        ),
      ),
    );
    await emit(tester, _halfOpen(_bookFold));
    expect(find.byKey(outerCompanion), findsOneWidget);

    inner.value = true;
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(outerCompanion), findsNothing);
    expect(
      tester.getRect(find.byKey(_companionKey)),
      const Rect.fromLTRB(410, 0, 800, 600),
    );

    inner.value = false;
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(outerCompanion), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Counter extends StatefulWidget {
  const _Counter({super.key});

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => taps++),
      child: const SizedBox.expand(),
    );
  }
}
