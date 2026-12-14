import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'avatar_picker.dart';
import 'bt.dart';
import 'main.dart';

/// Word packs for بكاسة. Every round picks one category + one secret word.
const Map<String, List<String>> kBakasaPacks = {
  'أكلات مصرية': ['كشري', 'ملوخية', 'بيتزا', 'كبسة', 'فطير مشلتت', 'شاورما', 'مسقعة', 'بامية', 'محشي', 'كفتة'],
  'أماكن': ['الأهرامات', 'الكورنيش', 'مول العرب', 'المترو', 'الجامعة', 'المستشفى', 'السوق', 'الشاطئ', 'المطار', 'السينما'],
  'شغل': ['اجتماع', 'كوباية شاي', 'إيميل', 'أوفر تايم', 'مشروع جديد', 'رئيس', 'عميل', 'فاتورة', 'سيرة ذاتية', 'استقالة'],
  'رياضة': ['كورة قدم', 'جيم', 'سباحة', 'جري', 'ماتش نهائي', 'مدرب', 'إصابة', 'طقم فريق', 'ملعب', 'تحكيم'],
  'سفر': ['باسبور', 'حقيبة', 'فندق', 'طيران', 'فيزا', 'أوتوبيس', 'خريطة', 'كاميرا', 'صرف عملة', 'انتظار'],
  'بيت': ['مطبخ', 'تلفزيون', 'غسالة', 'كنبة', 'لمبة', 'سجادة', 'شفاط', 'دولاب', 'باب', 'سطح'],
};

int outsidersFor(int players) {
  if (players <= 6) return 1;
  if (players <= 8) return 2;
  return 3;
}

/// Points for one voter given how many outsiders they picked correctly.
int voterPoints({required int outsiders, required int correctPicks}) {
  if (outsiders <= 1) return correctPicks >= 1 ? 100 : 0;
  if (outsiders == 2) return correctPicks >= 2 ? 200 : 0;
  return correctPicks * 100;
}

String? tallyVotes(Map<String, String> votes, List<String> players) {
  final counts = <String, int>{};
  for (final t in votes.values) {
    counts[t] = (counts[t] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  var best = -1;
  for (final c in counts.values) {
    if (c > best) best = c;
  }
  final top = counts.entries.where((e) => e.value == best).map((e) => e.key).toList();
  if (top.length != 1) return null;
  return top.first;
}

class BakasaRound {
  final String category;
  final String word;
  final List<String> players;
  final Set<String> outsiders;
  const BakasaRound({required this.category, required this.word, required this.players, required this.outsiders});
}

BakasaRound makeRound(List<String> players, Random rnd, {String? category, int? outsiders, bool fakeWord = false}) {
  final cat = category ?? kBakasaPacks.keys.elementAt(rnd.nextInt(kBakasaPacks.length));
  final words = kBakasaPacks[cat]!;
  final word = words[rnd.nextInt(words.length)];
  final n = (outsiders ?? outsidersFor(players.length)).clamp(1, max(1, players.length - 1)).toInt();
  final shuffled = List<String>.from(players)..shuffle(rnd);
  return BakasaRound(category: cat, word: word, players: List<String>.from(players), outsiders: shuffled.take(n).toSet());
}

enum BkPhase { lobby, setup, closed, scratch, word, outsider, questions, voting, result }

String arPlayers(int n) {
  if (n == 0) return 'مفيش لاعبين';
  if (n == 1) return 'لاعب واحد';
  if (n == 2) return 'لاعبان';
  if (n <= 10) return '$n لاعبين';
  return '$n لاعب';
}

class BakasaGamePage extends StatefulWidget {
  final BtService bt;
  final String name;
  final Link? link;
  final BkPhase? demoPhase;
  final String? demoWord;
  final String? demoCategory;
  final bool demoOutsider;
  final List<String>? demoPlayers;
  final Map<String, int>? demoScores;
  final int avatarIndex;
  const BakasaGamePage({
    super.key,
    required this.bt,
    required this.name,
    this.link,
    this.demoPhase,
    this.demoWord,
    this.demoCategory,
    this.demoOutsider = false,
    this.demoPlayers,
    this.avatarIndex = 0,
    this.demoScores,
  });

  @override
  State<BakasaGamePage> createState() => _BakasaGamePageState();
}

class _BakasaGamePageState extends State<BakasaGamePage> {
  Link? link;
  bool get isHost => link == null || link!.host;

  final List<Link> guests = [];
  final Map<String, Link> guestLinks = {};
  int _avatar = 0;

  /// Avatar index each remote player announced when joining.
  final Map<String, int> peerAvatars = {};

  /// The local player's own avatar comes from their saved choice; guests send
  /// theirs in the hello message; anyone else gets a stable name-derived one.
  String avatarFor(String p) {
    if (p == widget.name) return kAvatars[_avatar % kAvatars.length];
    final peer = peerAvatars[p];
    if (peer != null) return kAvatars[peer % kAvatars.length];
    final h = p.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0x7fffffff);
    return kAvatars[h % kAvatars.length];
  }
  final List<String> players = [];
  final Map<String, int> scores = {};
  final Map<String, Set<String>> votes = {};
  BkPhase phase = BkPhase.lobby;
  BakasaRound? round;
  String? myWord;
  String? myCategory;
  bool amOutsider = false;
  int roundNo = 0;

  // host setup
  String setupCat = kBakasaPacks.keys.first;
  int setupOutsiders = 1;
  bool fakeWordForOutsiders = false;
  bool showOutsidersAsTeam = true;

  // reveal state
  double scratched = 0;
  final Set<int> scratchedCells = {};
  StreamSubscription? sub;
  final rnd = Random();

  @override
  void initState() {
    super.initState();
    link = widget.link;
    _avatar = widget.avatarIndex;
    savedAvatarIndex().then((a) {
      if (mounted && a != _avatar) setState(() => _avatar = a);
    });
    players.add(widget.name);
    scores[widget.name] = 0;
    if (widget.demoPlayers != null) {
      players
        ..clear()
        ..addAll(widget.demoPlayers!);
      for (final p in players) {
        scores[p] = 0;
      }
      if (widget.demoScores != null) scores.addAll(widget.demoScores!);
      phase = widget.demoPhase ?? BkPhase.lobby;
      myWord = widget.demoWord;
      myCategory = widget.demoCategory;
      amOutsider = widget.demoOutsider;
      roundNo = 2;
      round = BakasaRound(
          category: widget.demoCategory ?? 'أكلات مصرية',
          word: widget.demoWord ?? 'كشري',
          players: players,
          outsiders: {players.last});
      setupOutsiders = outsidersFor(players.length);
      return;
    }
    if (link != null) {
      sub = widget.bt.lines(link!).listen(_onMessage);
      if (!link!.host) link!.send({'t': 'bk_hello', 'name': widget.name, 'a': _avatar});
    } else {
      widget.bt.onLink = (l) {
        guests.add(l);
        widget.bt.lines(l).listen((m) => _onGuestMessage(l, m));
        setState(() {});
      };
    }
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  void _broadcast(Map<String, dynamic> m) {
    for (final g in guests) {
      g.send(m);
    }
  }

  void _onGuestMessage(Link l, Map<String, dynamic> m) {
    final t = m['t'];
    if (t == 'bk_hello') {
      final a = m['a'];
      if (a is int) peerAvatars['${m['name']}'] = a;
      final n = '${m['name']}';
      guestLinks[n] = l;
      if (!players.contains(n)) players.add(n);
      scores.putIfAbsent(n, () => 0);
      final roster = {'t': 'bk_players', 'players': players};
      l.send(roster);
      _broadcast(roster);
      setState(() {});
    } else if (t == 'bk_vote') {
      final from = '${m['from']}';
      final picks = (m['picks'] as List).map((e) => '$e').toSet();
      setState(() => votes[from] = picks);
    }
  }

  void _onMessage(Map<String, dynamic> m) {
    final t = m['t'];
    if (t == 'bk_players') {
      setState(() {
        players
          ..clear()
          ..addAll((m['players'] as List).map((e) => '$e'));
        for (final p in players) {
          scores.putIfAbsent(p, () => 0);
        }
      });
    } else if (t == 'bk_card') {
      setState(() {
        myWord = m['word'] == null ? null : '${m['word']}';
        myCategory = '${m['cat']}';
        amOutsider = m['word'] == null;
        roundNo = (m['round'] as num).toInt();
        scratchedCells.clear();
        scratched = 0;
        phase = BkPhase.closed;
      });
    } else if (t == 'bk_phase') {
      setState(() => phase = BkPhase.values.firstWhere((p) => p.name == '${m['phase']}', orElse: () => phase));
    } else if (t == 'bk_result') {
      setState(() {
        phase = BkPhase.result;
        myWord = '${m['word']}';
        myCategory = '${m['cat']}';
        if (m['scores'] != null) {
          scores
            ..clear()
            ..addAll((m['scores'] as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
        }
        round = BakasaRound(
          category: '${m['cat']}',
          word: '${m['word']}',
          players: players,
          outsiders: (m['outsiders'] as List).map((e) => '$e').toSet(),
        );
      });
    }
  }

  // ---------------- host flow ----------------
  void _startRound() {
    final r = makeRound(players, rnd, category: setupCat, outsiders: setupOutsiders);
    round = r;
    roundNo++;
    _broadcast({'t': 'bk_players', 'players': players});
    for (final p in players) {
      final card = {
        't': 'bk_card',
        'word': r.outsiders.contains(p) ? null : r.word,
        'cat': r.category,
        'round': roundNo,
      };
      if (p == widget.name) {
        myWord = r.outsiders.contains(p) ? null : r.word;
        myCategory = r.category;
        amOutsider = r.outsiders.contains(p);
      } else {
        guestLinks[p]?.send(card);
      }
    }
    setState(() {
      scratchedCells.clear();
      scratched = 0;
      votes.clear();
      phase = BkPhase.closed;
    });
    _broadcast({'t': 'bk_phase', 'phase': 'closed'});
  }

  void _setPhase(BkPhase p) {
    setState(() => phase = p);
    _broadcast({'t': 'bk_phase', 'phase': p.name});
  }

  void _finishRound() {
    final r = round;
    if (r == null) return;
    for (final entry in votes.entries) {
      if (r.outsiders.contains(entry.key)) {
        scores[entry.key] = scores[entry.key] ?? 0;
        continue;
      }
      final correct = entry.value.where((p) => r.outsiders.contains(p)).length;
      scores[entry.key] = (scores[entry.key] ?? 0) + voterPoints(outsiders: r.outsiders.length, correctPicks: correct);
    }
    setState(() => phase = BkPhase.result);
    _broadcast({
      't': 'bk_result',
      'word': r.word,
      'cat': r.category,
      'outsiders': r.outsiders.toList(),
      'scores': scores,
    });
  }

  void _vote(Set<String> picks) {
    if (isHost) {
      setState(() => votes[widget.name] = picks);
    } else {
      link!.send({'t': 'bk_vote', 'from': widget.name, 'picks': picks.toList()});
      setState(() => votes[widget.name] = picks);
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(children: [
            _header(),
            const SizedBox(height: 10),
            Expanded(child: _body()),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    final title = switch (phase) {
      BkPhase.lobby => 'الأوضة',
      BkPhase.setup => 'إعداد الدور',
      BkPhase.closed || BkPhase.scratch => 'دور ${widget.name}',
      BkPhase.word => 'كلمتك',
      BkPhase.outsider => 'أنت برّه',
      BkPhase.questions => 'الأسئلة',
      BkPhase.voting => 'التصويت',
      BkPhase.result => 'النتيجة',
    };
    final sub = roundNo > 0
        ? 'الجولة $roundNo · ${myCategory ?? setupCat}'
        : '${arPlayers(players.length)} · بلوتوث';
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: kTx, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(color: kTx2, fontSize: 12)),
        ]),
      ),
      InkWell(
        key: const Key('bk_menu'),
        borderRadius: BorderRadius.circular(12),
        onTap: _openMenu,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.more_horiz, color: kTx2, size: 20),
        ),
      ),
    ]);
  }

  Widget _body() {
    switch (phase) {
      case BkPhase.lobby:
        return _lobby();
      case BkPhase.setup:
        return _setup();
      case BkPhase.closed:
        return _closedCard();
      case BkPhase.scratch:
        return _scratchCard();
      case BkPhase.word:
        return _wordCard();
      case BkPhase.outsider:
        return _outsiderCard();
      case BkPhase.questions:
        return _questions();
      case BkPhase.voting:
        return _voting();
      case BkPhase.result:
        return _result();
    }
  }

  Future<void> _openMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('الأوضة', style: TextStyle(color: kTx, fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 12),
            _menuRow('إزاي بنلعب؟', Icons.menu_book_outlined, () {
              Navigator.pop(sheetCtx);
              _showRules();
            }),
            const SizedBox(height: 8),
            _menuRow('اقفل الأوضة واطلع', Icons.logout_rounded, () {
              Navigator.pop(sheetCtx);
              Navigator.pop(context);
            }),
          ]),
        ),
      ),
    );
  }

  void _showRules() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('إزاي بنلعب؟', style: TextStyle(color: kTx, fontWeight: FontWeight.w900)),
        content: const Text(
          'كل واحد بيشوف كلمة سرّية، إلا البرّه بيشوف كلمة تانية.\n'
          'بناخد دور في الأسئلة، وبعدين نصوّت مين البرّه.\n'
          'كل اللي يصوّت صح بياخد +١٠٠، واللي برّه بياخد ٠.',
          style: TextStyle(color: kTx2, fontSize: 13.5, height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام', style: TextStyle(color: kLime))),
        ],
      ),
    );
  }

  Widget _menuRow(String label, IconData icon, VoidCallback onTap) => Material(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Icon(icon, color: kLime, size: 18),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      style: const TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
      );

  Widget _lobby() {
    return LayoutBuilder(builder: (ctx, c) {
      // Short screens (landscape, small phones) scroll instead of overflowing.
      if (c.maxHeight >= 560) return _lobbyBody();
      return SingleChildScrollView(child: SizedBox(height: 560, child: _lobbyBody()));
    });
  }

  Widget _lobbyBody() {
    return Column(children: [
      Expanded(
        child: Column(children: [
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: cardDeco(r: 16),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
                    child: Image.asset(
                      'assets/avatars/${avatarFor(p)}.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(p,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                  if (p == players.first)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: kLime.withValues(alpha: .18), borderRadius: BorderRadius.circular(999)),
                      child: const Text('المضيف', style: TextStyle(color: kLime, fontSize: 10.5, fontWeight: FontWeight.w800)),
                    ),
                  const SizedBox(width: 6),
                  Icon(p == widget.name || guestLinks.containsKey(p) || p == players.first ? Icons.wifi_tethering : Icons.hourglass_empty,
                      size: 15, color: kTx2),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          for (var slot = players.length; slot < 3; slot++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0x08FFFFFF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: kLine),
                ),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0x0AFFFFFF), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.person_add_alt_1_outlined, color: kTx2.withValues(alpha: .7), size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('مستني لاعب ${slot + 1}',
                        style: TextStyle(color: kTx2.withValues(alpha: .8), fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: cardDeco(r: 16),
            child: Row(children: [
              Icon(isHost ? Icons.wifi_tethering : Icons.hourglass_top_rounded, color: kLime, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(isHost ? 'خلّي أصحابك يفتحوا بلوتوث وينضموا' : 'مستني المضيف يبدأ الجولة',
                      style: const TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(isHost ? 'الأوضة ظاهرة باسم «شلة · ${widget.name}»' : 'لما يبدأ، هتوصلك كاربتك على طول',
                      style: const TextStyle(color: kTx2, fontSize: 11.5)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: cardDeco(r: 18),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('اسم الأوضة', style: TextStyle(color: kTx2.withValues(alpha: .8), fontSize: 12)),
                const SizedBox(height: 8),
                Text('شلة · ${widget.name}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kTx, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(isHost ? Icons.bluetooth_searching : Icons.bluetooth_connected,
                      size: 15, color: isHost ? kLime : kSky),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(isHost ? 'بلوتوث شغال · بنستنى الباقي' : 'متوصل بالمضيف',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: isHost ? kLime : kSky, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: cardDeco(r: 14),
        child: Row(children: [
          const Icon(Icons.groups_2_outlined, size: 16, color: kTx2),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${arPlayers(players.length)} · ${isHost ? 'أنت المضيف' : 'مستني المضيف'}',
                style: const TextStyle(color: kTx2, fontSize: 12.5)),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      bigButton(
        'يلا بينا',
        onTap: isHost && players.length >= 3 ? () => _setPhase(BkPhase.setup) : null,
      ),
      if (players.length < 3)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            isHost
                ? 'محتاجين ${3 - players.length} كمان عشان نبدأ'
                : 'المضيف مش هيبدأ غير لما يبقوا ٣',
            style: const TextStyle(color: kTx2, fontSize: 11.5),
          ),
        ),
    ]);
  }

  Widget _setup() {
    return Column(children: [
      Expanded(
        child: ListView(children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: cardDeco(r: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('الفئة', style: TextStyle(color: kTx2, fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in kBakasaPacks.keys)
                  GestureDetector(
                    onTap: () => setState(() => setupCat = c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: setupCat == c ? kLime.withValues(alpha: .2) : const Color(0x14FFFFFF),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: setupCat == c ? kLime : kLime.withValues(alpha: 0)),
                      ),
                      child: Text(c, style: TextStyle(color: setupCat == c ? kLime : kTx, fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: cardDeco(r: 16),
            child: Row(children: [
              const Expanded(child: Text('عدد البرّه', style: TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w800))),
              IconButton(
                onPressed: setupOutsiders > 1 ? () => setState(() => setupOutsiders--) : null,
                icon: const Icon(Icons.remove_circle_outline),
                color: kTx2,
              ),
              Text('$setupOutsiders', style: const TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
              IconButton(
                onPressed: setupOutsiders < max(1, players.length - 2) ? () => setState(() => setupOutsiders++) : null,
                icon: const Icon(Icons.add_circle_outline),
                color: kTx2,
              ),
            ]),
          ),
          const SizedBox(height: 10),
          _switchRow('كلمة وهمية للبرّه', fakeWordForOutsiders, (v) => setState(() => fakeWordForOutsiders = v)),
          const SizedBox(height: 8),
          _switchRow('إظهار البرّه كفريق', showOutsidersAsTeam, (v) => setState(() => showOutsidersAsTeam = v)),
        ]),
      ),
      bigButton('ابدأ التوزيع', onTap: _startRound),
    ]);
  }

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: cardDeco(r: 16),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w700))),
          Switch(value: value, onChanged: onChanged, activeThumbColor: kLime),
        ]),
      );

  Widget _closedCard() {
    return Column(children: [
      const Text('خربش الصورة عشان تعرف أنت جوة ولا برّه',
          textAlign: TextAlign.center,
          style: TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Expanded(
        child: GestureDetector(
          onTap: () => _setPhase(BkPhase.scratch),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2A2145), Color(0xFF1B1530)]),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: kLine),
            ),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.touch_app_outlined, color: kLime, size: 44),
              SizedBox(height: 12),
              Text('خربش', style: TextStyle(color: kLime, fontSize: 34, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('حرّك صباعك على الكارت', style: TextStyle(color: kTx2, fontSize: 13)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 10),
      bigButton('التالي', onTap: () => _setPhase(BkPhase.scratch)),
    ]);
  }

  Widget _scratchCard() {
    final word = myWord;
    return Column(children: [
      const Text('كمّل خربشة… الكلمة بتظهر واحدة واحدة',
          textAlign: TextAlign.center,
          style: TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Expanded(
        child: LayoutBuilder(builder: (ctx, cons) {
          final size = Size(cons.maxWidth, cons.maxHeight);
          return GestureDetector(
            onPanUpdate: (d) => _scratchAt(d.localPosition, size),
            onTapDown: (d) => _scratchAt(d.localPosition, size),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(children: [
                Positioned.fill(
                  child: Container(
                    color: const Color(0xFFEDE7F6),
                    alignment: Alignment.center,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(amOutsider ? 'برّه' : (word ?? ''),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: amOutsider ? kCoral : const Color(0xFF15101F),
                              fontSize: 40,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 6),
                      Text(amOutsider ? 'مفيش كلمة معاك' : 'متوريهوش لحد',
                          style: const TextStyle(color: Color(0xFF6B5F80), fontSize: 12.5)),
                    ]),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _ScratchPainter(scratchedCells, size)),
                ),
              ]),
            ),
          );
        }),
      ),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: scratched,
          minHeight: 6,
          backgroundColor: const Color(0x22FFFFFF),
          valueColor: const AlwaysStoppedAnimation(kLime),
        ),
      ),
      const SizedBox(height: 6),
      Text('${(scratched * 100).round()}% انكشف — كمّل والكارت يفتح لوحده',
          style: const TextStyle(color: kTx2, fontSize: 11.5)),
      const SizedBox(height: 10),
      bigButton(amOutsider ? 'شوف كارتي' : 'تمام، شفت', onTap: () => _setPhase(amOutsider ? BkPhase.outsider : BkPhase.word)),
    ]);
  }

  void _scratchAt(Offset p, Size size) {
    const cols = 10, rows = 14;
    final c = (p.dx / size.width * cols).floor().clamp(0, cols - 1);
    final r = (p.dy / size.height * rows).floor().clamp(0, rows - 1);
    final changed = scratchedCells.add(r * cols + c);
    if (changed) {
      final pct = scratchedCells.length / (cols * rows);
      setState(() => scratched = pct);
      if (pct >= .6) {
        _setPhase(amOutsider ? BkPhase.outsider : BkPhase.word);
      }
    }
  }

  Widget _wordCard() {
    return Column(children: [
      const Text('دي كلمتك السرية', style: TextStyle(color: kLime, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Expanded(
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(color: const Color(0xFFEDE7F6), borderRadius: BorderRadius.circular(22)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('الفئة: ${myCategory ?? ''}', style: const TextStyle(color: Color(0xFF6B5F80), fontSize: 13)),
            const SizedBox(height: 10),
            Text(myWord ?? '', textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF15101F), fontSize: 44, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('أنت جوة · متوريهوش لحد', style: TextStyle(color: Color(0xFF6B5F80), fontSize: 12.5)),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      const Text('الكارت بيختفي أول ما تدوس «تمام»', style: TextStyle(color: kTx2, fontSize: 11.5)),
      const SizedBox(height: 10),
      bigButton('تمام، شفت', onTap: () {
        setState(() => myWord = null);
        if (isHost) {
          _setPhase(BkPhase.questions);
        } else {
          _setPhase(BkPhase.questions);
        }
      }),
    ]);
  }

  Widget _outsiderCard() {
    return Column(children: [
      const Text('أنت برّه اللعبة', style: TextStyle(color: kCoral, fontSize: 15, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Expanded(
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(color: const Color(0xFFEDE7F6), borderRadius: BorderRadius.circular(22)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('مفيش كلمة معاك', style: const TextStyle(color: Color(0xFF6B5F80), fontSize: 13)),
            const SizedBox(height: 10),
            const Text('برّه', style: TextStyle(color: kCoral, fontSize: 52, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('اسأل وخّلي شكلك طبيعي', style: TextStyle(color: Color(0xFF6B5F80), fontSize: 12.5)),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      const Text('لو مسكوك، هيفضل لك تخمين الكلمة', style: TextStyle(color: kTx2, fontSize: 11.5)),
      const SizedBox(height: 10),
      bigButton('تمام، شفت', onTap: () => _setPhase(BkPhase.questions)),
    ]);
  }

  Widget _questions() {
    return Column(children: [
      Expanded(
        child: ListView(children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: cardDeco(r: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('كل واحد يسأل اللي بعده', style: TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              for (var i = 0; i < players.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: kSky.withValues(alpha: .16), borderRadius: BorderRadius.circular(9)),
                      child: Text('${i + 1}', style: const TextStyle(color: kSky, fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('${players[i]} يسأل ${players[(i + 1) % players.length]}',
                          style: const TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: cardDeco(r: 16),
            child: const Text('بعد الأسئلة: نقاش حر، وبعدها تصويت على مين برّه.',
                style: TextStyle(color: kTx2, fontSize: 12.5)),
          ),
        ]),
      ),
      bigButton('للتصويت', onTap: isHost ? () => _setPhase(BkPhase.voting) : null),
      if (!isHost)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('المضيف هو اللي يفتح التصويت', style: TextStyle(color: kTx2, fontSize: 11.5)),
        ),
    ]);
  }

  Widget _voting() {
    final picks = votes[widget.name] ?? <String>{};
    final limit = round?.outsiders.length ?? 1;
    return Column(children: [
      Text('مين برّه؟ (اختار $limit)', style: const TextStyle(color: kTx, fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      Expanded(
        child: ListView(children: [
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: p == widget.name
                    ? null
                    : () {
                        final next = Set<String>.from(picks);
                        if (next.contains(p)) {
                          next.remove(p);
                        } else {
                          if (next.length >= limit) next.remove(next.first);
                          next.add(p);
                        }
                        _vote(next);
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: cardDeco(border: picks.contains(p) ? kCoral : kLine),
                  child: Row(children: [
                    Expanded(child: Text(p, style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800))),
                    if (picks.contains(p)) const Icon(Icons.check_circle, color: kCoral, size: 18),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      Text('${votes.length} من ${players.length} صوّتوا (الأصوات مستخبية)',
          style: const TextStyle(color: kTx2, fontSize: 11.5)),
      const SizedBox(height: 8),
      bigButton('اكشف النتيجة', onTap: isHost && votes.isNotEmpty ? _finishRound : null),
    ]);
  }

  Widget _result() {
    final r = round;
    final sorted = players.toList()..sort((a, b) => (scores[b] ?? 0).compareTo(scores[a] ?? 0));
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(border: kCoral.withValues(alpha: .4), r: 18),
        child: Column(children: [
          const Text('اللي برّه هو', style: TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 6),
          Text(r?.outsiders.join(' · ') ?? '', style: const TextStyle(color: kCoral, fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('الكلمة كانت ${r?.word ?? ''}', style: const TextStyle(color: kTx, fontSize: 13)),
        ]),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: ListView(children: [
          for (final p in sorted)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: cardDeco(r: 16),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(2),
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(11)),
                    child: Image.asset('assets/avatars/${avatarFor(p)}.png', fit: BoxFit.contain),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p, style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800)),
                      if (r != null && r.outsiders.contains(p))
                        const Text('اللي برّه', style: TextStyle(color: kCoral, fontSize: 11)),
                    ]),
                  ),
                  Text('${scores[p] ?? 0}', style: const TextStyle(color: kLime, fontSize: 17, fontWeight: FontWeight.w900)),
                ]),
              ),
            ),
        ]),
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: cardDeco(r: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('الفئة: ${r?.category ?? ''}', style: const TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 4),
          Text('${players.length} لاعبين · ${r?.outsiders.length ?? 0} برّه',
              style: const TextStyle(color: kTx2, fontSize: 12)),
          if (r != null && r.outsiders.length == 1)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('كل اللي صوّت صح +١٠٠ · البرّه ٠', style: TextStyle(color: kTx2, fontSize: 11.5)),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      bigButton('دور جديد', onTap: isHost ? _startRound : null),
      const SizedBox(height: 6),
      bigButton('فورة جديدة · غيّر اللعبة', primary: false, onTap: () => Navigator.pop(context)),
    ]);
  }
}

class _ScratchPainter extends CustomPainter {
  final Set<int> revealed;
  final Size boardSize;
  _ScratchPainter(this.revealed, this.boardSize);
  @override
  void paint(Canvas canvas, Size size) {
    const cols = 10, rows = 14;
    final w = size.width / cols, h = size.height / rows;

    // base coat
    final base = Paint()..color = const Color(0xFF221A38);
    canvas.drawRect(Offset.zero & size, base);

    // diagonal hatch, drawn only on cells still covered
    final hatch = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1.4;
    canvas.save();
    final covered = Path();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        if (revealed.contains(r * cols + c)) continue;
        covered.addRect(Rect.fromLTWH(c * w, r * h, w + 0.5, h + 0.5));
      }
    }
    canvas.clipPath(covered);
    for (var x = -size.height; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), hatch);
    }
    canvas.restore();

    // neon corner brackets
    final neon = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7BD0FF);
    const inset = 16.0, arm = 34.0;
    canvas.drawPath(Path()
      ..moveTo(inset, inset + arm)
      ..lineTo(inset, inset)
      ..lineTo(inset + arm, inset), neon);
    canvas.drawPath(Path()
      ..moveTo(size.width - inset - arm, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset - arm),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFF8A8A));

    // label
    final tp = TextPainter(
      text: const TextSpan(
        text: 'خربش',
        style: TextStyle(color: Color(0xFFB8F04A), fontSize: 34, fontWeight: FontWeight.w900, fontFamily: 'Tajawal'),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));

    final hint = TextPainter(
      text: const TextSpan(
        text: 'حرّك صباعك على الكارت',
        style: TextStyle(color: Color(0xFFA79BC4), fontSize: 13, fontFamily: 'Tajawal'),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    hint.paint(canvas, Offset((size.width - hint.width) / 2, (size.height + tp.height) / 2 + 8));
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter old) => old.revealed.length != revealed.length || old.boardSize != boardSize;
}
