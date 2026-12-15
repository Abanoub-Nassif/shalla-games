import 'package:flutter/material.dart';

/// chess.com-style palette (from the visual spec).
class ChessPalette {
  static const bg = Color(0xFF262421);
  static const card = Color(0xFF413E3C);
  static const moveStrip = Color(0xFF1D1B1A);
  static const green = Color(0xFF81B64C);
  static const text = Color(0xFFE8E6E3);
  static const textDim = Color(0xFF9A958F);
}

class BoardTheme {
  final String name;
  final Color light;
  final Color dark;
  const BoardTheme(this.name, this.light, this.dark);
}

const List<BoardTheme> kBoardThemes = [
  BoardTheme('أخضر', Color(0xFFEBECD0), Color(0xFF739552)),
  BoardTheme('أزرق', Color(0xFFEAE9D2), Color(0xFF4B7399)),
  BoardTheme('بني', Color(0xFFF0D9B5), Color(0xFFB58863)),
];

/// Move classification badges: the label, the badge art in assets/badges,
/// and the colour it is tinted with.
class Badge {
  final String label;
  final String asset;
  final Color color;
  const Badge(this.label, this.asset, this.color);
}

const kBadgeBrilliant = Badge('Brilliant', 'assets/badges/brilliant.png', Color(0xFF26C2A3));
const kBadgeGreat = Badge('Great', 'assets/badges/great.png', Color(0xFF749BBF));
const kBadgeBest = Badge('Best', 'assets/badges/best.png', Color(0xFF81B64C));
const kBadgeExcellent = Badge('Excellent', 'assets/badges/excellent.png', Color(0xFF95BB4A));
const kBadgeGood = Badge('Good', 'assets/badges/good.png', Color(0xFF9A958F));
const kBadgeBook = Badge('Book', 'assets/badges/book.png', Color(0xFFA88865));
const kBadgeInaccuracy = Badge('Inaccuracy', 'assets/badges/inaccuracy.png', Color(0xFFF7C631));
const kBadgeMistake = Badge('Mistake', 'assets/badges/mistake.png', Color(0xFFFFA459));
const kBadgeMiss = Badge('Miss', 'assets/badges/blunder.png', Color(0xFFFF7769));
const kBadgeBlunder = Badge('Blunder', 'assets/badges/blunder.png', Color(0xFFFA412D));
