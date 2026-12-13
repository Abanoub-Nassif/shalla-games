import 'dart:math';

/// بكاسة round logic: secret roles, votes, scores. Pure, no UI, no network.
class Bakasa {
  static const String OUTSIDE = 'إنت بره اللعبة';

  static const List<List<String>> _cats = [
    ['أكل', 'كشري|ملوخية|فتة|بامية|محشي|حمام|فسيخ|رقاق|بسبوسة|كنافة|طعمية|كبدة'],
    ['أماكن', 'الهرم|خان الخليلي|الإسكندرية|أسوان|سيناء|الأقصر|المعادي|الزمالك|راس البر'],
    ['حيوانات', 'جمل|تمساح|قرش|بطة|فيل|قط|حصان|عصفور|زرافة|دودة'],
    ['مهن', 'مهندس|دكتور|نجار|سباك|كهربائي|طيار|حلاق|طباخ|صايغ'],
    ['رياضة', 'كورة|سباحة|ملاكمة|تنس|جري|مصارعة|سلة|كاراتيه'],
    ['حاجات في البيت', 'تلاجة|غسالة|تليفزيون|مروحة|كنبة|سجادة|تكييف|ميكروويف'],
    ['أفلام', 'الفيل الأزرق|الكيت كات|عمارة يعقوبيان|إبراهيم الأبيض|الجزيرة|هي فوضى'],
  ];

  final List<String> players = [];
  final Map<String, int> scores = {};
  String category = '', word = '';
  int outsider = -1;
  int round = 0;
  List<int> votes = [];
  String? result; // caught | outsider-guessed | outsider-missed
  bool guessedRight = false;
  final Random rnd;

  Bakasa(List<String> names, [Random? random]) : rnd = random ?? Random() {
    for (final n in names) {
      var u = n;
      var k = 2;
      while (players.contains(u)) {
        u = '$n $k';
        k++;
      }
      players.add(u);
      scores[u] = 0;
    }
  }

  void newRound() {
    final prev = category;
    var i = rnd.nextInt(_cats.length);
    var guard = 0;
    while (_cats[i][0] == prev && guard++ < 20) {
      i = rnd.nextInt(_cats.length);
    }
    category = _cats[i][0];
    final words = _cats[i][1].split('|');
    word = words[rnd.nextInt(words.length)];
    outsider = rnd.nextInt(players.length);
    votes = List<int>.filled(players.length, -1);
    result = null;
    guessedRight = false;
    round++;
  }

  String cardFor(int i) => i == outsider ? OUTSIDE : word;

  void vote(int voter, int target) {
    if (voter >= 0 && voter < votes.length) votes[voter] = target;
  }

  /// caught if the outsider has strictly the most votes
  bool tally() {
    final count = List<int>.filled(players.length, 0);
    for (final v in votes) {
      if (v >= 0 && v < count.length) count[v]++;
    }
    var top = 0, topIdx = -1;
    var tie = false;
    for (var i = 0; i < count.length; i++) {
      if (count[i] > top) {
        top = count[i];
        topIdx = i;
        tie = false;
      } else if (count[i] == top && top > 0) {
        tie = true;
      }
    }
    final caught = !tie && topIdx == outsider && top > 0;
    if (caught) {
      result = 'caught';
      for (var i = 0; i < votes.length; i++) {
        if (i != outsider && votes[i] == outsider) addScore(players[i], 100);
      }
    } else {
      result = 'guess';
    }
    return caught;
  }

  void guess(String w) {
    guessedRight = w == word;
    result = guessedRight ? 'outsider-guessed' : 'outsider-missed';
    if (guessedRight) addScore(players[outsider], 100);
  }

  void addScore(String p, int v) => scores[p] = (scores[p] ?? 0) + v;

  /// the real word plus three decoys from the same category
  List<String> guessOptions() {
    for (final c in _cats) {
      if (c[0] != category) continue;
      final all = c[1].split('|')..remove(word);
      all.shuffle(rnd);
      final out = <String>[word, ...all.take(3)]..shuffle(rnd);
      return out;
    }
    return [word];
  }
}
