import 'dart:async';

import 'package:duo_bridge/duo_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const Key _dialogKey = Key('dialog');

// 800x600 test surface with the fold in the middle.
const Rect _fold = Rect.fromLTWH(390, 0, 20, 600);

DuoState _open({required bool active}) => DuoState(
  isSupported: true,
  hingeStatus: active ? HingeStatus.partiallyOpen : HingeStatus.fullyOpen,
  divisions: <DuoRegion>[DuoRegion(rect: _fold, isActive: active)],
);

void main() {
  late StreamController<DuoState> states;

  setUp(() => states = StreamController<DuoState>());
  tearDown(() => states.close());

  Future<Rect> dialogRect(WidgetTester tester, DuoState state) async {
    await tester.pumpWidget(
      DuoScope(
        stream: states.stream,
        child: MaterialApp(
          builder:
              (BuildContext context, Widget? child) =>
                  DuoPopupSide(child: child ?? const SizedBox.shrink()),
          home: Builder(
            builder:
                (BuildContext context) => TextButton(
                  onPressed:
                      () => showDialog<void>(
                        context: context,
                        builder:
                            (_) => const Dialog(
                              insetPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: SizedBox(key: _dialogKey, height: 100),
                            ),
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      ),
    );
    states.add(state);
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return tester.getRect(find.byKey(_dialogKey));
  }

  testWidgets('a dialog on an open Duo sits right of the fold', (
    WidgetTester tester,
  ) async {
    final Rect dialog = await dialogRect(tester, _open(active: false));
    expect(dialog.left, greaterThanOrEqualTo(_fold.right));
    expect(dialog.right, lessThanOrEqualTo(800));
  });

  testWidgets('a dialog on a half-open Duo sits right of the fold', (
    WidgetTester tester,
  ) async {
    final Rect dialog = await dialogRect(tester, _open(active: true));
    expect(dialog.left, greaterThanOrEqualTo(_fold.right));
  });

  testWidgets('without a fold a dialog uses the whole screen', (
    WidgetTester tester,
  ) async {
    final Rect dialog = await dialogRect(
      tester,
      const DuoState(isSupported: true),
    );
    expect(dialog.left, lessThan(_fold.left));
    expect(dialog.right, greaterThan(_fold.right));
  });
}
