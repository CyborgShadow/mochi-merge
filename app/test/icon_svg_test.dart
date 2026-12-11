// Writes the app icon SVG when ICON is set (used to make the web/store icons).
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_merge/art.dart';

void main() {
  test('icon svg', () {
    final out = Platform.environment['ICON'];
    if (out == null) return;
    File(out).writeAsStringSync(pupSvg(10));
  });
}
