import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../l10n/app_locale.dart';

Future<T> withFoxLoading<T>(
  BuildContext context,
  String message,
  Future<T> Function() task, {
  Duration minimum = const Duration(milliseconds: 2500),
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: FoxWorkerAnimation(size: 190, message: message),
      ),
    ),
  );
  try {
    final results = await Future.wait<dynamic>([
      task(),
      Future<void>.delayed(minimum),
    ]);
    return results.first as T;
  } finally {
    if (navigator.mounted && navigator.canPop()) navigator.pop();
  }
}

enum FoxWorkerKind {
  tecnico('tecnico'),
  idraulico('idraulico'),
  muratore('muratore'),
  elettricista('elettricista'),
  falegname('falegname');

  const FoxWorkerKind(this.label);
  final String label;
}

class FoxWorkerAnimation extends StatefulWidget {
  const FoxWorkerAnimation({
    super.key,
    this.kind,
    this.size = 180,
    this.message,
    this.error = false,
  });

  final FoxWorkerKind? kind;
  final double size;
  final String? message;
  final bool error;

  @override
  State<FoxWorkerAnimation> createState() => _FoxWorkerAnimationState();
}

class _FoxWorkerAnimationState extends State<FoxWorkerAnimation>
    with SingleTickerProviderStateMixin {
  static int _nextKind = math.Random().nextInt(FoxWorkerKind.values.length);

  late final FoxWorkerKind _kind;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    if (widget.kind != null) {
      _kind = widget.kind!;
    } else {
      _kind = FoxWorkerKind.values[_nextKind % FoxWorkerKind.values.length];
      _nextKind++;
    }
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final message = (widget.message == null ? null : tr(widget.message!)) ??
        (widget.error
            ? tr(
                'Ops, qualcosa si è inceppato. La volpe ${tr(_kind.label)} è già al lavoro.')
            : tr(
                'Un attimo: la volpe ${tr(_kind.label)} sta sistemando tutto.'));
    return Semantics(
      label: message,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _FoxWorkerPainter(
                kind: _kind,
                progress: _controller.value,
                dark: Theme.of(context).brightness == Brightness.dark,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _FoxWorkerPainter extends CustomPainter {
  const _FoxWorkerPainter({
    required this.kind,
    required this.progress,
    required this.dark,
  });

  final FoxWorkerKind kind;
  final double progress;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 200;
    canvas.scale(s);
    final wave = math.sin(progress * math.pi * 2);
    final bob = wave * 3;
    final work = math.sin(progress * math.pi * 4) * 0.16;

    final bg = Paint()
      ..color = (dark ? const Color(0xFF2B3248) : const Color(0xFFFFE8D2))
          .withValues(alpha: 0.9);
    canvas.drawCircle(const Offset(100, 96), 82, bg);
    canvas.drawCircle(
      const Offset(100, 96),
      82,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFC2571B).withValues(alpha: 0.35),
    );

    _drawProp(canvas, wave);
    _drawTail(canvas, wave, bob);
    _drawBody(canvas, bob);
    _drawArmAndTool(canvas, bob, work);
    _drawHead(canvas, bob, wave);
    _drawSparkles(canvas, wave);
  }

  Color get _uniform => switch (kind) {
        FoxWorkerKind.tecnico => const Color(0xFF315C8C),
        FoxWorkerKind.idraulico => const Color(0xFF167A7F),
        FoxWorkerKind.muratore => const Color(0xFFB97D16),
        FoxWorkerKind.elettricista => const Color(0xFF6B4FA1),
        FoxWorkerKind.falegname => const Color(0xFF7A4A21),
      };

  Color get _hat => switch (kind) {
        FoxWorkerKind.tecnico => const Color(0xFF232C42),
        FoxWorkerKind.idraulico => const Color(0xFF1B9AAA),
        FoxWorkerKind.muratore => const Color(0xFFF2B705),
        FoxWorkerKind.elettricista => const Color(0xFFFFC53D),
        FoxWorkerKind.falegname => const Color(0xFF9C6644),
      };

  void _drawProp(Canvas canvas, double wave) {
    final paint = Paint()..color = const Color(0xFF8A94A6);
    switch (kind) {
      case FoxWorkerKind.tecnico:
        canvas.save();
        canvas.translate(154, 132);
        canvas.rotate(progress * math.pi * 2);
        for (var i = 0; i < 8; i++) {
          canvas.save();
          canvas.rotate(i * math.pi / 4);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-5, -28, 10, 15),
              const Radius.circular(3),
            ),
            paint,
          );
          canvas.restore();
        }
        canvas.drawCircle(Offset.zero, 21, paint);
        canvas.drawCircle(
          Offset.zero,
          8,
          Paint()
            ..color = dark ? const Color(0xFF2B3248) : const Color(0xFFFFE8D2),
        );
        canvas.restore();
      case FoxWorkerKind.idraulico:
        final pipe = Paint()
          ..color = const Color(0xFF5B7C99)
          ..strokeWidth = 15
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(143, 166), const Offset(143, 105), pipe);
        canvas.drawLine(const Offset(143, 105), const Offset(172, 105), pipe);
        final dropY = 118 + ((progress * 44) % 44);
        final drop = Path()
          ..moveTo(172, dropY)
          ..quadraticBezierTo(162, dropY + 15, 172, dropY + 22)
          ..quadraticBezierTo(182, dropY + 15, 172, dropY);
        canvas.drawPath(drop, Paint()..color = const Color(0xFF35A7D9));
      case FoxWorkerKind.muratore:
        final brick = Paint()..color = const Color(0xFFB55235);
        for (var row = 0; row < 3; row++) {
          for (var col = 0; col < 2; col++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(132 + col * 34 + (row.isOdd ? 8 : 0),
                    142 - row * 18, 30, 14),
                const Radius.circular(2),
              ),
              brick,
            );
          }
        }
      case FoxWorkerKind.elettricista:
        final glow = 0.55 + wave.abs() * 0.45;
        canvas.drawCircle(
          const Offset(158, 76),
          27,
          Paint()..color = const Color(0xFFFFD166).withValues(alpha: glow),
        );
        canvas.drawCircle(
            const Offset(158, 76), 17, Paint()..color = Colors.white);
        canvas.drawRect(
          const Rect.fromLTWH(150, 91, 16, 12),
          Paint()..color = const Color(0xFF5B6472),
        );
        final cable = Paint()
          ..color = const Color(0xFF232C42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        final path = Path()
          ..moveTo(158, 103)
          ..cubicTo(132, 122, 176, 132, 150, 164);
        canvas.drawPath(path, cable);
      case FoxWorkerKind.falegname:
        canvas.save();
        canvas.translate(154, 140);
        canvas.rotate(-0.12);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-34, -10, 68, 20),
            const Radius.circular(4),
          ),
          Paint()..color = const Color(0xFFC68B4E),
        );
        final grain = Paint()
          ..color = const Color(0xFF8A5A2B)
          ..strokeWidth = 2;
        canvas.drawLine(const Offset(-28, -3), const Offset(28, -3), grain);
        canvas.drawLine(const Offset(-28, 4), const Offset(28, 4), grain);
        canvas.restore();
    }
  }

  void _drawTail(Canvas canvas, double wave, double bob) {
    canvas.save();
    canvas.translate(61, 137 + bob);
    canvas.rotate(-0.25 + wave * 0.13);
    final tail = Path()
      ..moveTo(0, 0)
      ..cubicTo(-38, -4, -48, -38, -24, -54)
      ..cubicTo(-2, -42, 8, -18, 0, 0);
    canvas.drawPath(tail, Paint()..color = const Color(0xFFD96C27));
    final tip = Path()
      ..moveTo(-24, -54)
      ..cubicTo(-15, -43, -10, -34, -12, -25)
      ..cubicTo(-25, -29, -32, -40, -24, -54);
    canvas.drawPath(tip, Paint()..color = Colors.white);
    canvas.restore();
  }

  void _drawBody(Canvas canvas, double bob) {
    final body = Path()
      ..moveTo(66, 166 + bob)
      ..quadraticBezierTo(64, 112 + bob, 82, 100 + bob)
      ..lineTo(118, 100 + bob)
      ..quadraticBezierTo(136, 112 + bob, 134, 166 + bob)
      ..close();
    canvas.drawPath(body, Paint()..color = _uniform);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(82, 101 + bob, 36, 39),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFFFE1C2),
    );
    canvas.drawCircle(
        Offset(91, 116 + bob), 4, Paint()..color = const Color(0xFFF2B705));
    canvas.drawCircle(
        Offset(109, 116 + bob), 4, Paint()..color = const Color(0xFFF2B705));
    final shoe = Paint()..color = const Color(0xFF232C42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(62, 163 + bob, 34, 13),
        const Radius.circular(7),
      ),
      shoe,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(104, 163 + bob, 34, 13),
        const Radius.circular(7),
      ),
      shoe,
    );
  }

  void _drawArmAndTool(Canvas canvas, double bob, double work) {
    canvas.save();
    canvas.translate(126, 116 + bob);
    canvas.rotate(-0.55 + work);
    final arm = Paint()
      ..color = const Color(0xFFD96C27)
      ..strokeWidth = 15
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, const Offset(34, 12), arm);
    canvas.drawCircle(
        const Offset(36, 13), 9, Paint()..color = const Color(0xFF8A3B12));

    canvas.save();
    canvas.translate(38, 12);
    canvas.rotate(0.65);
    switch (kind) {
      case FoxWorkerKind.tecnico:
      case FoxWorkerKind.idraulico:
        final metal = Paint()
          ..color = const Color(0xFF5B6472)
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(0, 18), const Offset(0, -18), metal);
        canvas.drawArc(
          const Rect.fromLTWH(-13, -36, 26, 26),
          -0.4,
          4.6,
          false,
          Paint()
            ..color = const Color(0xFF5B6472)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round,
        );
      case FoxWorkerKind.muratore:
        canvas.drawLine(
          const Offset(0, 18),
          const Offset(0, -4),
          Paint()
            ..color = const Color(0xFF7A4A21)
            ..strokeWidth = 8
            ..strokeCap = StrokeCap.round,
        );
        final blade = Path()
          ..moveTo(-17, -5)
          ..lineTo(17, -5)
          ..lineTo(0, -34)
          ..close();
        canvas.drawPath(blade, Paint()..color = const Color(0xFF9AA5B5));
      case FoxWorkerKind.elettricista:
        canvas.drawLine(
          const Offset(0, 18),
          const Offset(0, -2),
          Paint()
            ..color = const Color(0xFFE4572E)
            ..strokeWidth = 11
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          const Offset(0, -2),
          const Offset(0, -30),
          Paint()
            ..color = const Color(0xFF9AA5B5)
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round,
        );
      case FoxWorkerKind.falegname:
        final saw = Path()
          ..moveTo(-5, 8)
          ..lineTo(38, -18)
          ..lineTo(42, -8);
        for (var i = 0; i < 7; i++) {
          saw.lineTo(36 - i * 6, -1 + (i.isEven ? 5 : 0));
        }
        saw.close();
        canvas.drawPath(saw, Paint()..color = const Color(0xFFB8C2D1));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-16, 2, 18, 22),
            const Radius.circular(5),
          ),
          Paint()..color = const Color(0xFF7A4A21),
        );
    }
    canvas.restore();
    canvas.restore();

    final leftArm = Paint()
      ..color = const Color(0xFFD96C27)
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(72, 118 + bob), Offset(52, 143 + bob), leftArm);
  }

  void _drawHead(Canvas canvas, double bob, double wave) {
    final orange = Paint()..color = const Color(0xFFD96C27);
    final darkOrange = Paint()..color = const Color(0xFF8A3B12);
    for (final side in [-1, 1]) {
      final ear = Path()
        ..moveTo(100 + side * 34, 62 + bob)
        ..lineTo(100 + side * 48, 18 + bob)
        ..lineTo(100 + side * 12, 38 + bob)
        ..close();
      canvas.drawPath(ear, orange);
      final inner = Path()
        ..moveTo(100 + side * 32, 54 + bob)
        ..lineTo(100 + side * 40, 30 + bob)
        ..lineTo(100 + side * 18, 42 + bob)
        ..close();
      canvas.drawPath(inner, darkOrange);
    }

    canvas.drawOval(
      Rect.fromCenter(center: Offset(100, 72 + bob), width: 82, height: 72),
      orange,
    );
    final muzzle = Path()
      ..moveTo(72, 78 + bob)
      ..quadraticBezierTo(100, 112 + bob, 128, 78 + bob)
      ..quadraticBezierTo(100, 91 + bob, 72, 78 + bob);
    canvas.drawPath(muzzle, Paint()..color = Colors.white);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(100, 91 + bob), width: 18, height: 12),
      Paint()..color = const Color(0xFF232C42),
    );
    final mouth = Paint()
      ..color = const Color(0xFF8A3B12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(100, 94 + bob), width: 28, height: 18),
      0.25,
      2.65,
      false,
      mouth,
    );

    final blink = progress > 0.46 && progress < 0.52;
    for (final x in [82.0, 118.0]) {
      if (blink) {
        canvas.drawLine(
          Offset(x - 6, 68 + bob),
          Offset(x + 6, 68 + bob),
          Paint()
            ..color = const Color(0xFF232C42)
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round,
        );
      } else {
        canvas.drawCircle(
            Offset(x, 68 + bob), 6, Paint()..color = const Color(0xFF232C42));
        canvas.drawCircle(
            Offset(x + 2, 66 + bob), 2, Paint()..color = Colors.white);
      }
    }

    final hat = Path()
      ..moveTo(61, 52 + bob)
      ..quadraticBezierTo(66, 24 + bob, 100, 23 + bob)
      ..quadraticBezierTo(134, 24 + bob, 139, 52 + bob)
      ..close();
    canvas.drawPath(hat, Paint()..color = _hat);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(55, 48 + bob, 90, 11),
        const Radius.circular(6),
      ),
      Paint()..color = _hat,
    );
    if (kind == FoxWorkerKind.muratore || kind == FoxWorkerKind.elettricista) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(93, 25 + bob, 14, 25),
          const Radius.circular(5),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
    }
  }

  void _drawSparkles(Canvas canvas, double wave) {
    final paint = Paint()
      ..color = const Color(0xFFF2B705).withValues(alpha: 0.75)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final points = [
      const Offset(34, 58),
      const Offset(166, 42),
      const Offset(42, 164)
    ];
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final r = 5 + ((wave + i) % 1).abs() * 4;
      canvas.drawLine(p + Offset(-r, 0), p + Offset(r, 0), paint);
      canvas.drawLine(p + Offset(0, -r), p + Offset(0, r), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FoxWorkerPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.kind != kind ||
      oldDelegate.dark != dark;
}
