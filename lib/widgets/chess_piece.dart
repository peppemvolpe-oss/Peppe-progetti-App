import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/board_themes.dart';
import '../l10n/app_locale.dart';

/// Pezzo di scacchi disegnato in vettoriale (CustomPainter), unico per
/// Scacchi classici, SCACCHIO, Multigiocatore, anteprime temi e
/// promozione.
///
/// I bianchi sono pieni avorio con contorno scuro, i neri pieni scuri
/// con contorno chiaro: leggibili su caselle chiare e scure e in tutti
/// i temi. Le dimensioni seguono la gerarchia classica: Re e Regina
/// più grandi, Torre/Alfiere/Cavallo medi, Pedone più piccolo.
///
/// [size] è il lato della casella (o lo spazio disponibile): il pezzo
/// viene centrato e ancorato alla stessa linea di base per tutti.
class ChessPieceWidget extends StatelessWidget {
  const ChessPieceWidget({
    super.key,
    required this.type,
    required this.isWhite,
    required this.size,
    this.style = PieceStyle.classico,
    this.fillColor,
    this.semanticLabel,
  });

  /// 'K', 'Q', 'R', 'B', 'N' o 'P'.
  final String type;

  /// true: pezzo bianco (avorio pieno); false: pezzo nero (scuro pieno).
  final bool isWhite;

  /// Lato della casella in pixel logici.
  final double size;

  final PieceStyle style;

  /// Colore di riempimento personalizzato (Multigiocatore: colore del
  /// giocatore). Contorno e dettagli si adattano alla luminosità.
  final Color? fillColor;

  final String? semanticLabel;

  static const Map<String, String> italianNames = {
    'K': 'Re',
    'Q': 'Regina',
    'R': 'Torre',
    'B': 'Alfiere',
    'N': 'Cavallo',
    'P': 'Pedone',
  };

  String get _label =>
      semanticLabel ??
      '${tr(italianNames[type] ?? type)} ${tr(isWhite ? 'bianco' : 'nero')}';

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Semantics(
      label: _label,
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ChessPiecePainter(
            type: type,
            isWhite: isWhite,
            style: style,
            fillColor: fillColor,
          ),
        ),
      ),
    );
  }
}

/// Fattore di grandezza per tipo, rispetto alla casella.
const Map<String, double> _scaleFor = {
  'K': 1.0,
  'Q': 0.96,
  'R': 0.89,
  'B': 0.91,
  'N': 0.89,
  'P': 0.74,
};

class _ChessPiecePainter extends CustomPainter {
  _ChessPiecePainter({
    required this.type,
    required this.isWhite,
    required this.style,
    this.fillColor,
  });

  final String type;
  final bool isWhite;
  final PieceStyle style;
  final Color? fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    if (side <= 0) return;

    // Palette.
    final Color fillTop;
    final Color fillBottom;
    final Color outline;
    final Color detail;
    if (fillColor != null) {
      final hsl = HSLColor.fromColor(fillColor!);
      fillTop =
          hsl.withLightness((hsl.lightness + 0.14).clamp(0.0, 1.0)).toColor();
      fillBottom =
          hsl.withLightness((hsl.lightness - 0.14).clamp(0.0, 1.0)).toColor();
      final light = fillColor!.computeLuminance() > 0.45;
      outline = light ? const Color(0xFF2B2118) : const Color(0xFFF3ECDC);
      detail = outline.withValues(alpha: 0.75);
    } else if (isWhite) {
      fillTop = const Color(0xFFFFFCF2);
      fillBottom = const Color(0xFFE7D7B4);
      outline = const Color(0xFF2B2118);
      detail = const Color(0xFF5A4632);
    } else {
      fillTop = const Color(0xFF4C4C52);
      fillBottom = const Color(0xFF131316);
      outline = const Color(0xFFF3ECDC);
      detail = const Color(0xFFE8DFC8);
    }

    final scale = _scaleFor[type] ?? 0.85;
    final unit = side * scale / 100.0;

    canvas.save();
    // Centra il pezzo nella casella, stessa base per tutti i tipi.
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(unit * 1.12, unit);
    canvas.translate(-50, -50);

    if (style == PieceStyle.semplice) {
      _paintLetter(canvas, fillTop, fillBottom, outline);
      canvas.restore();
      return;
    }

    final flat = style == PieceStyle.contorno;
    final strokeWidth = flat ? 5.2 : 3.4;

    // Ombra morbida sotto il pezzo.
    canvas.save();
    canvas.translate(0, 2.4);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);
    _drawShapes(canvas, shadowPaint, null, null);
    canvas.restore();

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = flat
          ? null
          : LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fillTop, fillBottom],
            ).createShader(const Rect.fromLTRB(15, 0, 85, 96));
    if (flat) {
      fillPaint.color =
          isWhite && fillColor == null ? const Color(0xFFF7EFDA) : fillBottom;
    }
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = outline;
    final detailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = flat ? 3.0 : 2.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = detail.withValues(alpha: flat ? 0.9 : 0.8);

    _drawShapes(canvas, fillPaint, strokePaint, detailPaint);
    canvas.restore();
  }

  void _paintLetter(
      Canvas canvas, Color fillTop, Color fillBottom, Color outline) {
    final circle = Path()
      ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 34));
    canvas.drawPath(
      circle,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [fillTop, fillBottom],
        ).createShader(const Rect.fromLTRB(16, 16, 84, 84)),
    );
    canvas.drawPath(
      circle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = outline,
    );
    final textPainter = TextPainter(
      text: TextSpan(
        text: type,
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: outline,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(50 - textPainter.width / 2, 50 - textPainter.height / 2),
    );
  }

  /// Disegna le forme del pezzo in coordinate 0..100.
  /// Con [stroke] e [detail] nulli disegna solo la sagoma (ombra).
  void _drawShapes(Canvas canvas, Paint fill, Paint? stroke, Paint? detail) {
    void shape(Path path) {
      canvas.drawPath(path, fill);
      if (stroke != null) canvas.drawPath(path, stroke);
    }

    void line(Path path) {
      if (detail != null) canvas.drawPath(path, detail);
    }

    Path base() => Path()
      ..moveTo(29, 79)
      ..lineTo(71, 79)
      ..lineTo(75, 89)
      ..quadraticBezierTo(75.5, 93, 71, 93)
      ..lineTo(29, 93)
      ..quadraticBezierTo(24.5, 93, 25, 89)
      ..close();

    Path collar(double x, double y, double w, double h) => Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h), Radius.circular(h / 2)));

    Path body(double topY, double topHalf, double bottomY, double bottomHalf) =>
        Path()
          ..moveTo(50 - topHalf, topY)
          ..lineTo(50 + topHalf, topY)
          ..cubicTo(50 + topHalf + 2, topY + (bottomY - topY) * 0.55,
              50 + bottomHalf, bottomY - 4, 50 + bottomHalf, bottomY)
          ..lineTo(50 - bottomHalf, bottomY)
          ..cubicTo(50 - bottomHalf, bottomY - 4, 50 - topHalf - 2,
              topY + (bottomY - topY) * 0.55, 50 - topHalf, topY)
          ..close();

    switch (type) {
      case 'P':
        shape(body(56, 13, 80, 19));
        shape(collar(31, 50, 38, 9));
        shape(Path()
          ..moveTo(39, 52)
          ..cubicTo(38, 42, 42, 38, 50, 38)
          ..cubicTo(58, 38, 62, 42, 61, 52)
          ..close());
        shape(Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 27), radius: 13)));
        shape(base());
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
      case 'R':
        shape(body(50, 16, 80, 20));
        shape(collar(30, 44, 40, 8));
        // Merlatura.
        shape(Path()
          ..moveTo(28, 46)
          ..lineTo(28, 15)
          ..lineTo(39, 15)
          ..lineTo(39, 25)
          ..lineTo(45, 25)
          ..lineTo(45, 15)
          ..lineTo(55, 15)
          ..lineTo(55, 25)
          ..lineTo(61, 25)
          ..lineTo(61, 15)
          ..lineTo(72, 15)
          ..lineTo(72, 46)
          ..close());
        shape(base());
        line(Path()
          ..moveTo(34, 35)
          ..lineTo(66, 35));
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
      case 'N':
        // Testa di cavallo di profilo, rivolta a sinistra.
        shape(Path()
          ..moveTo(33, 82)
          ..cubicTo(31, 70, 33, 60, 40, 52)
          ..cubicTo(34, 50, 27, 47, 23.5, 43)
          ..lineTo(21.5, 35)
          ..cubicTo(21, 31, 25, 28.5, 30, 28)
          ..cubicTo(36, 20, 42, 15, 47, 12.5)
          ..lineTo(48.5, 5)
          ..lineTo(55, 11)
          ..lineTo(61, 6.5)
          ..lineTo(62.5, 15)
          ..cubicTo(71, 22, 76, 34, 75.5, 48)
          ..cubicTo(75, 62, 72.5, 73, 70, 82)
          ..close());
        shape(base());
        if (detail != null) {
          // Occhio e narice.
          final dot = Paint()..color = detail.color;
          canvas.drawCircle(const Offset(43, 25), 2.4, dot);
          canvas.drawCircle(const Offset(27, 34), 1.9, dot);
          // Bocca e mascella.
          line(Path()
            ..moveTo(23, 41)
            ..cubicTo(28, 43, 33, 43.5, 38, 42));
          line(Path()
            ..moveTo(40, 52)
            ..cubicTo(44, 46, 45, 40, 44, 33));
          // Criniera.
          line(Path()
            ..moveTo(63, 20)
            ..cubicTo(69, 30, 70, 44, 67, 58));
          line(Path()
            ..moveTo(57, 18)
            ..cubicTo(63, 28, 64, 42, 61, 55));
        }
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
      case 'B':
        shape(body(66, 14, 80, 19));
        shape(collar(32, 59, 36, 8));
        // Mitria.
        shape(Path()
          ..moveTo(50, 15)
          ..cubicTo(61, 25, 66, 35, 65, 47)
          ..cubicTo(64, 55, 58, 61, 50, 61)
          ..cubicTo(42, 61, 36, 55, 35, 47)
          ..cubicTo(34, 35, 39, 25, 50, 15)
          ..close());
        shape(Path()
          ..addOval(Rect.fromCircle(center: const Offset(50, 11), radius: 5)));
        shape(base());
        // Taglio diagonale della mitria.
        if (detail != null) {
          canvas.drawLine(
            const Offset(41, 46),
            const Offset(59, 31),
            Paint()
              ..color = detail.color
              ..strokeWidth = 4.2
              ..strokeCap = StrokeCap.round,
          );
        }
        line(Path()
          ..moveTo(40, 55)
          ..cubicTo(46, 58, 54, 58, 60, 55));
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
      case 'Q':
        shape(body(58, 16, 80, 21));
        // Corona a cinque punte.
        shape(Path()
          ..moveTo(28, 54)
          ..lineTo(25, 26)
          ..lineTo(33, 38)
          ..lineTo(38.5, 19)
          ..lineTo(44.5, 33)
          ..lineTo(50, 15)
          ..lineTo(55.5, 33)
          ..lineTo(61.5, 19)
          ..lineTo(67, 38)
          ..lineTo(75, 26)
          ..lineTo(72, 54)
          ..cubicTo(60, 59, 40, 59, 28, 54)
          ..close());
        for (final (x, y) in [
          (25.0, 21.0),
          (38.5, 14.0),
          (50.0, 10.0),
          (61.5, 14.0),
          (75.0, 21.0),
        ]) {
          shape(Path()
            ..addOval(Rect.fromCircle(center: Offset(x, y), radius: 4.2)));
        }
        shape(collar(30, 52, 40, 8));
        shape(base());
        line(Path()
          ..moveTo(36, 46)
          ..cubicTo(44, 50, 56, 50, 64, 46));
        line(Path()
          ..moveTo(42, 64)
          ..cubicTo(41, 70, 40, 75, 39, 79));
        line(Path()
          ..moveTo(58, 64)
          ..cubicTo(59, 70, 60, 75, 61, 79));
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
      case 'K':
      default:
        shape(body(58, 16, 80, 21));
        // Cupola della corona.
        shape(Path()
          ..moveTo(31, 54)
          ..cubicTo(29, 38, 37, 27, 50, 27)
          ..cubicTo(63, 27, 71, 38, 69, 54)
          ..cubicTo(58, 59, 42, 59, 31, 54)
          ..close());
        // Croce.
        shape(Path()
          ..moveTo(46.5, 24)
          ..lineTo(46.5, 17)
          ..lineTo(40, 17)
          ..lineTo(40, 10.5)
          ..lineTo(46.5, 10.5)
          ..lineTo(46.5, 4)
          ..lineTo(53.5, 4)
          ..lineTo(53.5, 10.5)
          ..lineTo(60, 10.5)
          ..lineTo(60, 17)
          ..lineTo(53.5, 17)
          ..lineTo(53.5, 24)
          ..close());
        shape(collar(29, 51, 42, 9));
        shape(base());
        line(Path()
          ..moveTo(36, 44)
          ..cubicTo(42, 36, 58, 36, 64, 44));
        line(Path()
          ..moveTo(42, 64)
          ..cubicTo(41, 70, 40, 75, 39, 79));
        line(Path()
          ..moveTo(58, 64)
          ..cubicTo(59, 70, 60, 75, 61, 79));
        line(Path()
          ..moveTo(33, 86)
          ..lineTo(67, 86));
    }
  }

  @override
  bool shouldRepaint(_ChessPiecePainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.isWhite != isWhite ||
      oldDelegate.style != style ||
      oldDelegate.fillColor != fillColor;
}
