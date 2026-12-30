// Generátor ikony aplikace PRogress.
//
// Nejde o test aplikace, ale o skript, který vykreslí ikonu přes dart:ui
// (bez externích grafických nástrojů) a uloží zdrojové PNG pro balíček
// flutter_launcher_icons. Spuštění z kořene projektu:
//
//   flutter test tool/icon/generate_icon_test.dart
//   dart run flutter_launcher_icons
//
// Motiv je kreslený cestami, ne textem: `flutter test` používá testovací
// font Ahem, který místo písmen kreslí čtverečky.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tmavé pozadí aplikace (AppColors.background).
const _background = Color(0xFF0A0C0A);

/// Limetkový akcent (AppColors.primary).
const _accent = Color(0xFFC8F53A);

/// Strana výsledného obrázku v pixelech.
const _size = 1024.0;

/// Kostra monogramu „PR“ v souřadnicích 0–1000 × 0–720 (šířka × výška).
///
/// Tloušťka tahu je 160 jednotek, písmena mají geometrický, tučný řez
/// odpovídající nadpisům aplikace.
const _glyphWidth = 1000.0;
const _glyphHeight = 720.0;
const _stroke = 160.0;

/// Vykreslí monogram „PR“ vycentrovaný na [center] o celkové šířce [width].
void _paintMonogram(Canvas canvas, Offset center, double width) {
  final scale = width / _glyphWidth;
  canvas
    ..save()
    ..translate(
      center.dx - _glyphWidth * scale / 2,
      center.dy - _glyphHeight * scale / 2,
    )
    ..scale(scale);

  final fill = Paint()
    ..color = _accent
    ..isAntiAlias = true;

  // P začíná na x = 0, R na x = 540; obě písmena jsou 460 jednotek široká.
  canvas
    ..drawPath(_letterP(0), fill)
    ..drawPath(_letterR(540), fill)
    ..restore();
}

/// Obrys písmene P (dřík + bříško) s levým okrajem na [left].
Path _letterP(double left) {
  return Path.combine(PathOperation.union, _stem(left), _bowl(left));
}

/// Obrys písmene R: P doplněné o šikmou nožku.
Path _letterR(double left) {
  final leg = Path()
    ..moveTo(left + 160, 380)
    ..lineTo(left + 315, 380)
    ..lineTo(left + 460, _glyphHeight)
    ..lineTo(left + 280, _glyphHeight)
    ..close();
  return Path.combine(PathOperation.union, _letterP(left), leg);
}

/// Svislý dřík přes celou výšku písmene.
Path _stem(double left) {
  return Path()
    ..addRect(Rect.fromLTWH(left, 0, _stroke, _glyphHeight));
}

/// Bříško písmene P/R: horní polovina se zaobleným pravým okrajem a
/// čtvercovým vnitřním otvorem se zaoblenou pravou stranou.
Path _bowl(double left) {
  const bowlHeight = 460.0;
  const outerRadius = bowlHeight / 2;
  const innerRadius = outerRadius - _stroke;
  final right = left + 460;

  final outer = Path()
    ..moveTo(left, 0)
    ..lineTo(right - outerRadius, 0)
    ..arcToPoint(
      Offset(right - outerRadius, bowlHeight),
      radius: const Radius.circular(outerRadius),
    )
    ..lineTo(left, bowlHeight)
    ..close();

  final innerLeft = left + _stroke;
  final inner = Path()
    ..moveTo(innerLeft, _stroke)
    ..lineTo(right - outerRadius, _stroke)
    ..arcToPoint(
      Offset(right - outerRadius, bowlHeight - _stroke),
      radius: const Radius.circular(innerRadius),
    )
    ..lineTo(innerLeft, bowlHeight - _stroke)
    ..close();

  return Path.combine(PathOperation.difference, outer, inner);
}

/// Vykreslí ikonu do PNG.
///
/// [withBackground] = plná ikona (iOS, web, Windows, starší Android);
/// bez pozadí = popředí adaptivní ikony Androidu. [motifWidth] je šířka
/// monogramu v pixelech.
Future<List<int>> _renderPng({
  required bool withBackground,
  required double motifWidth,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const rect = Rect.fromLTWH(0, 0, _size, _size);

  if (withBackground) {
    canvas.drawRect(rect, Paint()..color = _background);
  }
  // Opticky mírně nad středem, protože R má nožku dole a působí těžší.
  _paintMonogram(canvas, const Offset(_size / 2, _size / 2 - 4), motifWidth);

  final picture = recorder.endRecording();
  final image = await picture.toImage(_size.toInt(), _size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  testWidgets('vygeneruje zdrojové PNG ikony aplikace', (tester) async {
    await tester.runAsync(() async {
      Directory('assets/icon').createSync(recursive: true);

      // Plná ikona: monogram zabírá ~56 % šířky, takže přežije zaoblení
      // rohů na iOS i kruhovou masku „maskable“ ikony na webu (80 %).
      final full = await _renderPng(withBackground: true, motifWidth: 580);
      File('assets/icon/app_icon.png').writeAsBytesSync(full);

      // Popředí adaptivní ikony: bezpečná zóna je kruh o průměru 66/108
      // plochy (~626 px). Monogram 500 × 360 px má úhlopříčku ~616 px,
      // takže se do kruhu vejde celý včetně rohů.
      final foreground = await _renderPng(
        withBackground: false,
        motifWidth: 500,
      );
      File('assets/icon/app_icon_foreground.png').writeAsBytesSync(foreground);
    });

    expect(File('assets/icon/app_icon.png').existsSync(), isTrue);
    expect(File('assets/icon/app_icon_foreground.png').existsSync(), isTrue);
  });
}
