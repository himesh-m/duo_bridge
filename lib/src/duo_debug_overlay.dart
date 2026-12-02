import 'package:flutter/widgets.dart';

import 'package:duo_bridge/src/duo_scope.dart';
import 'package:duo_bridge/src/duo_state.dart';

/// Draws fold (blue) and camera (red) regions plus hinge info over [child].
/// Use while auditing screens in the iPhone Duo simulator. Wrap the whole app
/// (inside DuoScope) so view coordinates line up with this widget's.
class DuoDebugOverlay extends StatelessWidget {
  const DuoDebugOverlay({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final DuoState state = DuoScope.of(context);
    return Stack(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _RegionPainter(state)),
          ),
        ),
        Positioned(
          left: 8,
          bottom: 8,
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.all(6),
              color: const Color(0xAA000000),
              child: Text(
                state.isSupported
                    ? 'hinge: ${state.hingeStatus.name} '
                        '${state.hingeAngleDegrees?.toStringAsFixed(0) ?? '-'}°\n'
                        'fold: ${state.foldAxis?.name ?? 'none'}'
                    : 'duo_bridge: unsupported',
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 11,
                  // Sits above MaterialApp's Material, so no inherited text style.
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RegionPainter extends CustomPainter {
  _RegionPainter(this.state);
  final DuoState state;

  @override
  void paint(Canvas canvas, Size size) {
    void draw(DuoRegion r, Color color) {
      canvas.drawRect(
        r.rect,
        Paint()..color = color.withAlpha(r.isActive ? 110 : 40),
      );
    }

    for (final DuoRegion d in state.divisions) {
      draw(d, const Color(0xFF2962FF));
    }
    for (final DuoRegion o in state.occlusions) {
      draw(o, const Color(0xFFD50000));
    }
  }

  @override
  bool shouldRepaint(_RegionPainter old) => old.state != state;
}
