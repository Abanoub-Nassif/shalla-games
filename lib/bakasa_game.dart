import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'bt.dart';
import 'main.dart';

/// Word packs for بكاسة. Every round picks one category + one secret word.
const Map<String, List<String>> kBakasaPacks = {
  'أكل': ['كشري', 'ملوخية', 'بيتزا', 'كبسة', 'فطير مشلتت', 'شاورما', 'مسقعة', 'بامية', 'محشي', 'كفتة'],
  'أماكن': ['الأهرامات', 'الكورنيش', 'مول العرب', 'المترو', 'الجامعة', 'المستشفى', 'السوق', 'الشاطئ', 'المطار', 'السينما'],
  'شغل': ['اجتماع', 'كوباية شاي', 'إيميل', 'أوفر تايم', 'مشروع جديد', 'رئيس', 'عميل', 'فاتورة', 'سيرة ذاتية', 'استقالة'],
  'رياضة': ['كورة قدم', 'جيم', 'سباحة', 'جري', 'ماتش نهائي', 'مدرب', 'إصابة', 'طقم فريق', 'ملعب', 'تحكيم'],
  'سفر': ['باسبور', 'حقيبة', 'فندق', 'طيران', 'فيزا', 'أوتوبيس', 'خريطة', 'كاميرا', 'صرف عملة', 'انتظار'],
  'بيت': ['مطبخ', 'تلفزيون', 'غسالة', 'كنبة', 'لمبة', 'سجادة', 'شفاط', 'دولاب', 'باب', 'سطح'],
};

/// Spyfall-style round rules: how many outsiders for a given table size.
int outsidersFor(int players) {
  if (players <= 4) return 1;
  if (players <= 6) return 1;
  if (players <= 8) return 2;
  return 3;
}

/// Tally votes: name -> target. Returns the accused (most votes, random on tie)
/// or null when there is a tie for the top.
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

BakasaRound makeRound(List<String> players, Random rnd) {
  final cat = kBakasaPacks.keys.elementAt(rnd.nextInt(kBakasaPacks.length));
  final words = kBakasaPacks[cat]!;
  final word = words[rnd.nextInt(words.length)];
  final n = outsidersFor(players.length).clamp(1, players.length - 1);
  final shuffled = List<String>.from(players)..shuffle(rnd);
  return BakasaRound(category: cat, word: word, players: List<String>.from(players), outsiders: shuffled.take(n).toSet());
}

enum BakasaPhase { lobby, scribble, questions, voting, reveal }

class BakasaGamePage extends StatefulWidget {
  final BtService bt;
  final String name;
  final Link? link;
  final BakasaPhase? demoPhase;
  final String? demoWord;
  final String? demoCategory;
  final bool demoOutsider;
  final List<String>? demoPlayers;
  final Map<String, String>? demoHints;
  final String? demoOutcome;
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
    this.demoHints,
    this.demoOutcome,
  });

  @override
  State<BakasaGamePage> createState() => _BakasaGamePageState();
}

class _BakasaGamePageState extends State<BakasaGamePage> {
  Link? link;
  bool get isHost => link == null || link!.host;

  final List<Link> guests = [];
  final Map<String, Link> guestLinks = {};
  final List<String> players = [];
  final Map<String, String> hints = {};
  final Map<String, String> votes = {};
  BakasaPhase phase = BakasaPhase.lobby;
  BakasaRound? round;
  String? myWord;
  String? myCategory;
  bool amOutsider = false;
  String? accused;
  String? outcome;
  int roundNo = 0;
  final hintCtl = TextEditingController();
  StreamSubscription? sub;
  final rnd = Random();

  @override
  void initState() {
    super.initState();
    link = widget.link;
    players.add(widget.name);
    if (widget.demoPlayers != null) {
      players
        ..clear()
        ..addAll(widget.demoPlayers!);
      phase = widget.demoPhase ?? BakasaPhase.lobby;
      myWord = widget.demoWord;
      myCategory = widget.demoCategory;
      amOutsider = widget.demoOutsider;
      if (widget.demoHints != null) hints.addAll(widget.demoHints!);
      outcome = widget.demoOutcome;
      roundNo = 1;
      round = BakasaRound(category: widget.demoCategory ?? '', word: widget.demoWord ?? '', players: players, outsiders: {players.last});
      return;
    }
    if (link != null) {
      sub = widget.bt.lines(link!).listen(_onMessage);
      if (!link!.host) link!.send({'t': 'bk_hello', 'name': widget.name});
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
    hintCtl.dispose();
    super.dispose();
  }

  void _broadcast(Map<String, dynamic> m) {
    for (final g in guests) {
      g.send(m);
    }
  }

  void _onGuestMessage(Link l, Map<String, dynamic> m) {
    if (m['t'] == 'bk_hello') {
      final n = '${m['name']}';
      guestLinks[n] = l;
      if (!players.contains(n)) players.add(n);
      l.send({'t': 'bk_players', 'players': players});
      _broadcast({'t': 'bk_players', 'players': players});
      setState(() {});
      return;
    }
    if (m['t'] == 'bk_hint') {
      setState(() => hints['${m['from']}'] = '${m['text']}');
      _broadcast({'t': 'bk_hints', 'hints': hints});
      return;
    }
    if (m['t'] == 'bk_vote') {
      setState(() => votes['${m['from']}'] = '${m['target']}');
      return;
    }
  }

  void _onMessage(Map<String, dynamic> m) {
    final t = m['t'];
    if (t == 'bk_hello') {
      final n = '${m['name']}';
      if (!players.contains(n)) players.add(n);
      setState(() {});
    } else if (t == 'bk_players') {
      final list = (m['players'] as List).map((e) => '$e').toList();
      setState(() {
        players
          ..clear()
          ..addAll(list);
      });
    } else if (t == 'bk_role') {
      setState(() {
        myWord = m['word'] == null ? null : '${m['word']}';
        myCategory = '${m['cat']}';
        amOutsider = m['word'] == null;
        roundNo = (m['round'] as num).toInt();
        phase = BakasaPhase.scribble;
        hints.clear();
        votes.clear();
        accused = null;
        outcome = null;
      });
    } else if (t == 'bk_phase') {
      setState(() => phase = BakasaPhase.values.firstWhere((p) => p.name == '${m['phase']}', orElse: () => phase));
    } else if (t == 'bk_hint') {
      setState(() => hints['${m['from']}'] = '${m['text']}');
    } else if (t == 'bk_hints') {
      final map = (m['hints'] as Map).map((k, v) => MapEntry('$k', '$v'));
      setState(() => hints
        ..clear()
        ..addAll(map));
    } else if (t == 'bk_reveal') {
      setState(() {
        phase = BakasaPhase.reveal;
        accused = m['accused'] == null ? null : '${m['accused']}';
        outcome = '${m['outcome']}';
        myWord = m['word'] == null ? myWord : '${m['word']}';
        myCategory = '${m['cat']}';
      });
    }
  }

  // ---------- host actions ----------
  void _startRound() {
    final r = makeRound(players, rnd);
    round = r;
    roundNo++;
    // tell everyone the roster, then each player their own card privately
    _broadcast({'t': 'bk_players', 'players': players});
    for (final p in players) {
      if (p == widget.name) {
        myWord = r.outsiders.contains(p) ? null : r.word;
        myCategory = r.category;
        amOutsider = r.outsiders.contains(p);
        continue;
      }
      final l = guestLinks[p];
      l?.send({
        't': 'bk_role',
        'word': r.outsiders.contains(p) ? null : r.word,
        'cat': r.category,
        'round': roundNo,
      });
    }
    setState(() {
      phase = BakasaPhase.scribble;
      hints.clear();
      votes.clear();
      accused = null;
      outcome = null;
    });
    _broadcast({'t': 'bk_phase', 'phase': 'scribble'});
  }

  void _toQuestions() {
    setState(() => phase = BakasaPhase.questions);
    _broadcast({'t': 'bk_phase', 'phase': 'questions'});
  }

  void _toVoting() {
    setState(() => phase = BakasaPhase.voting);
    _broadcast({'t': 'bk_phase', 'phase': 'voting'});
  }

  void _reveal() {
    final r = round;
    if (r == null) return;
    final acc = tallyVotes(votes, players);
    final crewWon = acc != null && r.outsiders.contains(acc);
    final msg = acc == null
        ? 'تعادل في الأصوات — البرّه كسبوا'
        : crewWon
            ? 'الفريق كسب: $acc كان برّه'
            : 'البرّه كسبوا: $acc مش برّه';
    setState(() {
      phase = BakasaPhase.reveal;
      accused = acc;
      outcome = msg;
    });
    _broadcast({
      't': 'bk_reveal',
      'accused': acc,
      'outcome': msg,
      'word': r.word,
      'cat': r.category,
      'outsiders': r.outsiders.toList(),
    });
  }

  void _sendHint() {
    final text = hintCtl.text.trim();
    if (text.isEmpty) return;
    if (isHost) {
      hints[widget.name] = text;
      _broadcast({'t': 'bk_hints', 'hints': hints});
      setState(() {});
    } else {
      link!.send({'t': 'bk_hint', 'from': widget.name, 'text': text});
      setState(() => hints[widget.name] = text);
    }
    hintCtl.clear();
  }

  void _vote(String target) {
    if (isHost) {
      votes[widget.name] = target;
      setState(() {});
    } else {
      link!.send({'t': 'bk_vote', 'from': widget.name, 'target': target});
      setState(() => votes[widget.name] = target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: Text(isHost ? 'بكاسة · الأوضة' : 'بكاسة',
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
                child: Text('${players.length} لاعبين', style: const TextStyle(color: kTx2, fontSize: 12))),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: switch (phase) {
            BakasaPhase.lobby => _lobby(),
            BakasaPhase.scribble => _scribble(),
            BakasaPhase.questions => _questions(),
            BakasaPhase.voting => _voting(),
            BakasaPhase.reveal => _revealView(),
          },
        ),
      ),
    );
  }

  Widget _lobby() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(border: kCoral.withValues(alpha: .3)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('اللوبي', style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(isHost ? 'خلّي أصحابك ينضموا للأوضة على البلوتوث' : 'مستني المضيف يبدأ الجولة',
              style: const TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in players)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(999)),
                child: Text(p, style: const TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
          ]),
        ]),
      ),
      const Spacer(),
      if (isHost) bigButton('ابدأ الجولة', onTap: players.length >= 3 ? _startRound : null),
      if (!isHost)
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('لما المضيف يبدأ، هتوصلك كاربتك', textAlign: TextAlign.center, style: TextStyle(color: kTx2, fontSize: 12)),
        ),
    ]);
  }

  Widget _scribble() {
    final mine = hints[widget.name];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(border: kCoral.withValues(alpha: .35)),
        child: Column(children: [
          Text('الجولة $roundNo · ${myCategory ?? ''}', style: const TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 8),
          Text(amOutsider ? 'أنت برّه 🤫' : (myWord ?? '…'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: amOutsider ? kCoral : kLime, fontSize: amOutsider ? 20 : 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(amOutsider ? 'متكشفش نفسك — خمّن الكلمة من كلام الناس' : 'اكتب خربشتك من غير ما تقول الكلمة',
              textAlign: TextAlign.center, style: const TextStyle(color: kTx2, fontSize: 11.5)),
        ]),
      ),
      const SizedBox(height: 12),
      if (mine == null) ...[
        TextField(
          controller: hintCtl,
          textAlign: TextAlign.right,
          maxLength: 40,
          style: const TextStyle(color: kTx),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'خربشتك…',
            filled: true,
            fillColor: kCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: kLine)),
          ),
        ),
        const SizedBox(height: 8),
        bigButton('ابعت الخربشة', onTap: _sendHint),
      ] else
        Container(
          padding: const EdgeInsets.all(12),
          decoration: cardDeco(),
          child: Text('خربشتك: $mine', style: const TextStyle(color: kTx, fontSize: 13)),
        ),
      const SizedBox(height: 12),
      Expanded(
        child: ListView(children: [
          for (final e in hints.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 90, child: Text(e.key, style: const TextStyle(color: kTx2, fontSize: 12))),
                Expanded(child: Text(e.value, style: const TextStyle(color: kTx, fontSize: 13))),
              ]),
            ),
        ]),
      ),
      if (isHost) bigButton('الأسئلة', onTap: _toQuestions),
    ]);
  }

  Widget _questions() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(border: kSky.withValues(alpha: .35)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الأسئلة', style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('كل واحد يسأل اللي بعده سؤال واحد، والكل يجاوب.',
              style: TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 12),
          for (var i = 0; i < players.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text('${players[i]} → ${players[(i + 1) % players.length]}',
                    style: const TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w700))),
              ]),
            ),
        ]),
      ),
      const Spacer(),
      if (isHost) bigButton('للتصويت', onTap: _toVoting),
    ]);
  }

  Widget _voting() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('مين برّه؟', style: TextStyle(color: kTx, fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      Expanded(
        child: ListView(children: [
          for (final p in players)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: p == widget.name ? null : () => _vote(p),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: cardDeco(border: votes[widget.name] == p ? kCoral : kLine),
                  child: Row(children: [
                    Expanded(child: Text(p, style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w800))),
                    if (votes[widget.name] == p) const Icon(Icons.check_circle, color: kCoral, size: 18),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      if (isHost)
        Column(children: [
          Text('${votes.length} من ${players.length} صوّتوا', style: const TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 6),
          bigButton('اكشف النتيجة', onTap: votes.length >= 2 ? _reveal : null),
        ]),
    ]);
  }

  Widget _revealView() {
    final r = round;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: cardDeco(border: kLime.withValues(alpha: .4)),
        child: Column(children: [
          Text(outcome ?? '', textAlign: TextAlign.center,
              style: const TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          if (r != null) ...[
            Text('الكلمة: ${r.word}', style: const TextStyle(color: kLime, fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('الفئة: ${r.category}', style: const TextStyle(color: kTx2, fontSize: 12)),
            const SizedBox(height: 8),
            Text('البرّه: ${r.outsiders.join(' · ')}', style: const TextStyle(color: kCoral, fontSize: 13)),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: ListView(children: [
          for (final e in hints.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 90, child: Text(e.key, style: const TextStyle(color: kTx2, fontSize: 12))),
                Expanded(child: Text(e.value, style: const TextStyle(color: kTx, fontSize: 13))),
              ]),
            ),
        ]),
      ),
      if (isHost) bigButton('جولة جديدة', onTap: _startRound),
    ]);
  }
}
