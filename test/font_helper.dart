import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadArabicFont() async {
  final loader = FontLoader('Tajawal')
    ..addFont(rootBundle.load('assets/fonts/Tajawal-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Tajawal-Bold.ttf'));
  await loader.load();
}
