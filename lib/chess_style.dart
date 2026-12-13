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

/// Move classification colours from the spec.
class Badge {
  final String label;
  final String symbol;
  final Color color;
  const Badge(this.label, this.symbol, this.color);
}

const kBadgeBrilliant = Badge('Brilliant', '!!', Color(0xFF26C2A3));
const kBadgeGreat = Badge('Great', '!', Color(0xFF749BBF));
const kBadgeBest = Badge('Best', '★', Color(0xFF81B64C));
const kBadgeExcellent = Badge('Excellent', '✓', Color(0xFF95BB4A));
const kBadgeGood = Badge('Good', '·', Color(0xFF9A958F));
const kBadgeBook = Badge('Book', '📖', Color(0xFFA88865));
const kBadgeInaccuracy = Badge('Inaccuracy', '?!', Color(0xFFF7C631));
const kBadgeMistake = Badge('Mistake', '?', Color(0xFFFFA459));
const kBadgeMiss = Badge('Miss', '×', Color(0xFFFF7769));
const kBadgeBlunder = Badge('Blunder', '??', Color(0xFFFA412D));
