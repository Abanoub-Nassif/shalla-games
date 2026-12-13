import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chess.dart';
import 'bakasa.dart';
import 'bt.dart';
import 'avatar_picker.dart';
import 'engine.dart';
import 'analysis_page.dart';

const kBg = Color(0xFF141021), kBg2 = Color(0xFF1B1530), kCard = Color(0xFF221A38);
const kCard2 = Color(0xFF2A2145), kLine = Color(0x14FFFFFF);
const kTx = Color(0xFFF6F2FF), kTx2 = Color(0xFFA79BC4);
const kLime = Color(0xFFB8F04A), kCoral = Color(0xFFFF6B6B), kSky = Color(0xFF6BC5FF), kAmber = Color(0xFFFFC94A);

void main() => runApp(const ShallaApp());

class ShallaApp extends StatelessWidget {
  const ShallaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'الشلة جيمز',
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: kBg,
          colorScheme: const ColorScheme.dark(primary: kLime, secondary: kSky, surface: kCard),
          fontFamily: 'sans',
        ),
        home: const AvatarScreen(),
      );
}

BoxDecoration cardDeco({Color border = kLine, double r = 22, Gradient? g}) => BoxDecoration(
      gradient: g ?? const LinearGradient(colors: [kCard2, kCard], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: border),
    );

Widget pill(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: c.withValues(alpha: .16), borderRadius: BorderRadius.circular(999)),
      child: Text(t, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );

Widget bigButton(String t, {bool primary = true, VoidCallback? onTap, Color color = kLime}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: primary ? color : const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: primary ? null : Border.all(color: kLine),
            ),
            child: Text(t,
                style: TextStyle(
                    color: primary ? const Color(0xFF12100F) : kTx,
                    fontWeight: FontWeight.w900,
                    fontSize: 15)),
          ),
        ),
      ),
    );

/* ------------------------------- home ------------------------------- */
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final bt = BtService();
  String name = '';
  String? lastMatch;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        name = p.getString('name') ?? '';
        lastMatch = p.getString('lastMatch');
      });
    });
  }

  Future<void> askName() async {
    final c = TextEditingController(text: name);
    final v = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('اسمك إيه؟'),
        content: TextField(controller: c, autofocus: true, maxLength: 14),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('تمام')),
        ],
      ),
    );
    if (v != null && v.isNotEmpty) {
      final p = await SharedPreferences.getInstance();
      await p.setString('name', v);
      setState(() => name = v);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF9C6BFF), Color(0xFF5B2EC7)]),
                    borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(7),
                child: Image.asset('assets/pieces/wN.png', fit: BoxFit.contain),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الشلة جيمز', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: kTx)),
                  Text('من غير نت · بلوتوث بس', style: TextStyle(fontSize: 11, color: kTx2)),
                ]),
              ),
              TextButton(onPressed: askName, child: Text(name.isEmpty ? 'اكتب اسمك' : name, style: const TextStyle(color: kLime))),
            ]),
            const SizedBox(height: 18),
            _gameCard('بكاسة', 'كلمة مخفية · ٤ لـ ٨ لاعبين', 'assets/icons/spy.png', kCoral, () async {
              if (name.isEmpty) return askName();
              await Navigator.push(context, MaterialPageRoute(builder: (_) => BakasaPage(bt: bt, name: name)));
              setState(() {});
            }),
            const SizedBox(height: 12),
            _gameCard('شطرنج', 'مع اللي حواليك أو على نفس الجهاز', 'assets/pieces/wN.png', kSky, () async {
              if (name.isEmpty) return askName();
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ChessModesPage(bt: bt, name: name)));
              setState(() {});
            }),
            const Spacer(),
            if (lastMatch != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: cardDeco(),
                child: Row(children: [
                  const Text('★', style: TextStyle(color: kAmber)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(lastMatch!, style: const TextStyle(color: kTx, fontSize: 12.5))),
                ]),
              ),
            bigButton('اسمي: ${name.isEmpty ? '—' : name}', primary: false, onTap: askName),
          ]),
        ),
      ),
    );
  }

  Widget _gameCard(String title, String sub, String iconAsset, Color color, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: cardDeco(border: color.withValues(alpha: .3), r: 26),
          child: Row(children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(18)),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(9),
              child: Image.asset(iconAsset, fit: BoxFit.contain),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(color: kTx2, fontSize: 11.5)),
              ]),
            ),
            Icon(Icons.chevron_left, color: color, size: 26),
          ]),
        ),
      );
}

/* --------------------------- chess mode pick --------------------------- */
class ChessModesPage extends StatelessWidget {
  final BtService bt;
  final String name;
  const ChessModesPage({super.key, required this.bt, required this.name});

  Future<void> _engineTest(BuildContext context) async {
    final sw = Stopwatch()..start();
    String msg;
    try {
      final eng = await StockfishEngine.instance();
      final ev = await eng.analyse(const <String>[], movetimeMs: 600);
      sw.stop();
      msg = 'المحرك شغال ✅\nالعمق: ${ev.depth ?? '-'}\nالنقلة: ${ev.best}\nالتقييم: ${ev.mate != null ? 'مات في ${ev.mate}' : ((ev.cp ?? 0) / 100).toStringAsFixed(2)}\nالوقت: ${sw.elapsedMilliseconds} مللي ثانية';
    } catch (e) {
      sw.stop();
      msg = 'المحرك مش شغال ❌\n$e';
    }
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('اختبار المحرك', style: TextStyle(color: kTx, fontWeight: FontWeight.w900)),
        content: Text(msg, style: const TextStyle(color: kTx2, height: 1.6)),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام', style: TextStyle(color: kLime)))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('شطرنج'), backgroundColor: kBg),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: cardDeco(border: kSky.withValues(alpha: .3)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مع اللي حواليك', style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              const Text('أوضة بلوتوث — كل واحد على موبايله', style: TextStyle(color: kTx2, fontSize: 12)),
              bigButton('شوف الأوضات', onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => RoomsPage(bt: bt, name: name, game: 'chess')))),
            ]),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kTx2),
              onPressed: () => _engineTest(context),
              icon: const Icon(Icons.speed_rounded, size: 16),
              label: const Text('اختبر المحرك', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: cardDeco(border: kLime.withValues(alpha: .3)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('على نفس الجهاز', style: TextStyle(color: kTx, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              const Text('موبايل واحد · البورد بيقلب لوحده', style: TextStyle(color: kTx2, fontSize: 12)),
              bigButton('ابدأ',
                  color: kLime,
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ChessPage(bt: bt, name: name, local: true)))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/* ------------------------------- rooms ------------------------------- */
class RoomsPage extends StatefulWidget {
  final BtService bt;
  final String name;
  final String game;
  const RoomsPage({super.key, required this.bt, required this.name, required this.game});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  bool hosting = false;

  @override
  void initState() {
    super.initState();
    widget.bt.onChange = () => setState(() {});
    widget.bt.onLink = (link) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => widget.game == 'chess'
                ? ChessPage(bt: widget.bt, name: widget.name, local: false, link: link)
                : BakasaPage(bt: widget.bt, name: widget.name, link: link)),
      );
    };
    widget.bt.scan();
  }

  @override
  Widget build(BuildContext context) {
    final bt = widget.bt;
    return Scaffold(
      appBar: AppBar(title: const Text('الأوضات اللي حواليك'), backgroundColor: kBg),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(bt.scanning ? 'بيدوّر…' : '${bt.rooms.length} أوضة', style: const TextStyle(color: kTx2, fontSize: 12)),
          const SizedBox(height: 10),
          Expanded(
            child: ListView(children: [
              for (final r in bt.rooms)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: cardDeco(r: 20),
                  child: Row(children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF9C6BFF), Color(0xFF5B2EC7)]),
                          borderRadius: BorderRadius.circular(14)),
                      alignment: Alignment.center,
                      child: Text(r.name.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text('أوضة ${r.name}', style: const TextStyle(color: kTx, fontWeight: FontWeight.w900, fontSize: 14))),
                    TextButton(
                      onPressed: () async {
                        final link = await bt.join(r);
                        if (link != null && mounted) {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                                builder: (_) => widget.game == 'chess'
                                    ? ChessPage(bt: bt, name: widget.name, local: false, link: link)
                                    : BakasaPage(bt: bt, name: widget.name, link: link)),
                          );
                        }
                      },
                      child: const Text('دخول', style: TextStyle(color: kLime, fontWeight: FontWeight.w900)),
                    ),
                  ]),
                ),
              if (bt.rooms.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: cardDeco(border: kLine),
                  child: const Text('مفيش أوضة دلوقتي — اعمل أوضة وخلّي أصحابك يشوفوها',
                      textAlign: TextAlign.center, style: TextStyle(color: kTx2, fontSize: 12.5, height: 1.7)),
                ),
            ]),
          ),
          if (hosting)
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: cardDeco(border: kAmber.withValues(alpha: .5)),
              child: Column(children: [
                Text(bt.discoverable ? 'أوضتك ظاهرة باسم «شلة · ${widget.name}»' : 'مقدرتش أخلّي الجهاز ظاهر',
                    style: TextStyle(color: bt.discoverable ? kAmber : kCoral, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                const Text('مستني حد يدخل…', style: TextStyle(color: kTx2, fontSize: 11.5)),
              ]),
            ),
          bigButton('اعمل أوضة', onTap: () async {
            final ok = await bt.host(widget.name);
            setState(() => hosting = ok);
          }),
        ]),
      ),
    );
  }
}

/* ------------------------------- chess ------------------------------- */
class ChessPage extends StatefulWidget {
  final BtService bt;
  final String name;
  final bool local;
  final Link? link;
  const ChessPage({super.key, required this.bt, required this.name, required this.local, this.link});
  @override
  State<ChessPage> createState() => _ChessPageState();
}

class _ChessPageState extends State<ChessPage> {
  final Chess game = Chess();
  final List<Move> played = [];
  final Map<String, int> reps = {};
  final List<String> review = [];
  Timer? ticker;
  int sel = -1;
  List<Move> selMoves = [];
  int lastFrom = -1, lastTo = -1;
  int clockW = 600000, clockB = 600000;
  int since = 0;
  bool running = true;
  String? result, reason;
  bool flipped = false;
  bool viewOnly = false;
  bool analyzing = false;
  Link? link;
  StreamSubscription? sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final n in const ['wK','wQ','wR','wB','wN','wP','bK','bQ','bR','bB','bN','bP']) {
      precacheImage(AssetImage('assets/pieces/$n.png'), context);
    }
  }

  @override
  void initState() {
    super.initState();
    link = widget.link;
    since = DateTime.now().millisecondsSinceEpoch;
    ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted || result != null) return;
      final side = game.white;
      final rem = (side ? clockW : clockB) - (DateTime.now().millisecondsSinceEpoch - since);
      if (rem <= 0) {
        end(side ? '0-1' : '1-0', 'time');
      } else {
        setState(() {});
      }
    });
    if (link != null) {
      sub = widget.bt.lines(link!).listen(handle);
      if (!link!.host) {
        link!.send({'t': 'hello', 'name': widget.name});
      }
    }
  }

  int rem(bool white) {
    final base = white ? clockW : clockB;
    if (result != null || !running || game.white != white) return base;
    return base - (DateTime.now().millisecondsSinceEpoch - since);
  }

  String fmt(int ms) {
    final t = (ms < 0 ? 0 : ms) ~/ 1000;
    return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }

  void settle() {
    if (result != null) return;
    final d = DateTime.now().millisecondsSinceEpoch - since;
    if (game.white) {
      clockW -= d;
    } else {
      clockB -= d;
    }
    since = DateTime.now().millisecondsSinceEpoch;
  }

  void handle(Map<String, dynamic> m) {
    final t = m['t'];
    if (t == 'move' && result == null) {
      final f = fromAlgebraic('${m['f']}'), to = fromAlgebraic('${m['to']}');
      final promo = '${m['p'] ?? ''}'.isEmpty ? 0 : '${m['p']}'.codeUnitAt(0);
      for (final mv in game.legal()) {
        if (mv.from == f && mv.to == to && (promo == 0 || mv.promo == promo)) {
          settle();
          play(mv, fromNet: true);
          return;
        }
      }
    } else if (t == 'resign' && result == null) {
      end(game.white ? '0-1' : '1-0', 'resign');
    } else if (t == 'rematch') {
      restart();
    } else if (t == 'hello') {
      setState(() {});
    }
  }

  void play(Move m, {bool fromNet = false}) {
    if (!fromNet && link != null) {
      link!.send({'t': 'move', 'f': sq(m.from), 'to': sq(m.to), if (m.promo != 0) 'p': String.fromCharCode(m.promo)});
    }
    game.apply(m);
    played.add(m);
    lastFrom = m.from;
    lastTo = m.to;
    sel = -1;
    selMoves.clear();
    final k = game.fenKey();
    reps[k] = (reps[k] ?? 0) + 1;
    final st = game.status(repetition: reps[k] ?? 0);
    if (st.over) {
      end(st.result!, st.reason!);
      return;
    }
    setState(() {});
  }

  void end(String r, String why) {
    if (played.isEmpty && why != 'time') return;
    setState(() {
      result = r;
      reason = why;
      running = false;
    });
    SharedPreferences.getInstance().then((p) {
      final line = r == '1-0' ? 'كسبت' : r == '0-1' ? 'خسرت' : 'تعادل';
      p.setString('lastMatch', '$line · $why · ${played.length} نقلة');
    });
  }

  void restart() {
    setState(() {
      game.b.setAll(0, List<int>.filled(64, 0));
      final fresh = Chess();
      game.b.setAll(0, fresh.b);
      game.whiteToMove = true;
      game.ck = game.cq = game.CK = game.CQ = true;
      game.ep = -1;
      game.half = 0;
      played.clear();
      reps.clear();
      review.clear();
      result = null;
      reason = null;
      running = true;
      clockW = clockB = 600000;
      since = DateTime.now().millisecondsSinceEpoch;
      lastFrom = lastTo = -1;
      sel = -1;
      selMoves.clear();
      flipped = false;
    });
  }

  void tap(int i) {
    if (result != null) return;
    if (!widget.local && link != null && (game.white ? 1 : -1) != mySide) return;
    final p = game.at(i);
    final promos = selMoves.where((m) => m.to == i && m.promo != 0).toList();
    if (promos.length > 1) {
      showDialog(
        context: context,
        builder: (_) => SimpleDialog(
          title: const Text('ترقّي لإيه؟'),
          children: [
            for (final pair in [['وزير', 'Q'], ['قلعة', 'R'], ['فيل', 'B'], ['حصان', 'N']])
              SimpleDialogOption(
                onPressed: () {
                  Navigator.pop(context);
                  final mv = promos.firstWhere((m) => m.promo == pair[1].codeUnitAt(0));
                  settle();
                  play(mv);
                },
                child: Text(pair[0]),
              ),
          ],
        ),
      );
      return;
    }
    for (final m in selMoves) {
      if (m.to == i) {
        settle();
        play(m);
        return;
      }
    }
    if (p != 0 && colorOf(p) == (game.white ? 1 : -1)) {
      sel = i;
      selMoves = game.legal().where((m) => m.from == i).toList();
    } else {
      sel = -1;
      selMoves.clear();
    }
    setState(() {});
  }

  int get mySide => widget.local ? (game.white ? 1 : -1) : (link?.host ?? true ? 1 : -1);

  Future<void> analyse() async {
    setState(() => analyzing = true);
    final moves = List<Move>.from(played);
    final sans = <String>[];
    final c = Chess();
    for (final m in moves) {
      c.apply(m);
      sans.add(c.sanList.isEmpty ? m.uci : c.sanList.last);
    }
    setState(() => analyzing = false);
    if (!mounted) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => AnalysisPage(moves: moves, sans: sans, whiteAtBottom: true)));
  }

  @override
  void dispose() {
    ticker?.cancel();
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool topWhite = widget.local ? flipped : (mySide == -1);
    final topName = widget.local ? (topWhite ? 'أبيض' : 'أسود') : (topWhite == (mySide == 1) ? widget.name : 'الخصم');
    final botName = widget.local ? (topWhite ? 'أسود' : 'أبيض') : (topWhite != (mySide == 1) ? widget.name : 'الخصم');
    final topTurn = topWhite == game.white;
    final botTurn = !topWhite == game.white;
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, cons) {
          final compact = cons.maxHeight < 560;
          final barH = compact ? 48.0 : 56.0;
          final gap = compact ? 4.0 : 8.0;
          final landscape = cons.maxWidth > cons.maxHeight * 1.2;
          if (landscape) {
            final side = [cons.maxHeight - 16, cons.maxWidth - 240, 560.0].reduce((a, b) => a < b ? a : b);
            final dprL = MediaQuery.of(context).devicePixelRatio;
            final cellL = (side * dprL / 8).floorToDouble() / dprL;
            return Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Row(children: [
                SizedBox.square(dimension: cellL * 8, child: _board(cellL)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    SizedBox(height: 56, child: _playerRow(topName, topWhite, topWhite ? clockW : clockB, topTurn && result == null)),
                    const SizedBox(height: 8),
                    SizedBox(height: 56, child: _playerRow(botName, !topWhite, !topWhite ? clockW : clockB, botTurn && result == null)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: kTx2, minimumSize: const Size(120, 48)),
                        icon: const Icon(Icons.flag_outlined, size: 16),
                        label: const Text('استسلم', style: TextStyle(fontSize: 14)),
                        onPressed: _confirmResign,
                      ),
                    ),
                  ]),
                ),
              ]),
            );
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Column(children: [
              Row(children: [
                pill(widget.local ? 'على نفس الجهاز' : 'بلوتوث', widget.local ? kLime : kSky),
                const Spacer(),
                if (!widget.local && result == null)
                  pill(game.white ? 'دور ${mySide == 1 ? 'الأبيض' : 'الأسود'}' : 'دور ${mySide == -1 ? 'الأبيض' : 'الأسود'}', kTx2),
              ]),
              const SizedBox(height: 6),
              SizedBox(height: barH, child: _playerRow(widget.local ? '' : topName, topWhite, topWhite ? clockW : clockB, topTurn && result == null)),
              SizedBox(height: gap),
              _boardArea(cons, compact),
              SizedBox(height: gap),
              SizedBox(height: barH, child: _playerRow(widget.local ? '' : botName, !topWhite, !topWhite ? clockW : clockB, botTurn && result == null)),
              const SizedBox(height: 6),
              if (result == null) Expanded(child: _movesPanel()) else const Spacer(flex: 1),
              if (result != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: cardDeco(border: kLime.withValues(alpha: .4)),
                  child: Text(
                    result == '1/2-1/2' ? 'تعادل · ${_reasonAr()}' : '${result == '1-0' ? 'الأبيض كسب' : 'الأسود كسب'} · ${_reasonAr()}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kTx, fontWeight: FontWeight.w900),
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: bigButton(analyzing ? 'بيحلّل…' : 'حلّل الماتش', primary: false, onTap: analyzing ? null : analyse)),
                  const SizedBox(width: 8),
                  Expanded(child: bigButton('ماتش جديد', onTap: () {
                    if (link != null) link!.send({'t': 'rematch'});
                    restart();
                  })),
                ]),
                if (review.isNotEmpty)
                  Container(
                    height: 96,
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: cardDeco(),
                    child: ListView(children: [
                      for (final r in review)
                        Text(r, style: const TextStyle(color: kTx2, fontSize: 11.5, fontFamily: 'monospace')),
                    ]),
                  ),
              ] else
                SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                          foregroundColor: kTx2, minimumSize: const Size(120, 48), padding: const EdgeInsets.symmetric(horizontal: 14)),
                      icon: const Icon(Icons.flag_outlined, size: 16),
                      label: const Text('استسلم', style: TextStyle(fontSize: 14)),
                      onPressed: _confirmResign,
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
    );
  }

  Future<void> _confirmResign() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('تستسلم؟', style: TextStyle(color: kTx, fontWeight: FontWeight.w900)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لأ', style: TextStyle(color: kTx2))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('أيوه', style: TextStyle(color: kCoral))),
        ],
      ),
    );
    if (ok != true) return;
    if (link != null) link!.send({'t': 'resign'});
    end(game.white ? '0-1' : '1-0', 'resign');
  }

  String _reasonAr() {
    switch (reason) {
      case 'time':
        return 'الوقت خلص';
      case 'resign':
        return 'استسلام';
      case 'checkmate':
        return 'كش مات';
      case 'stalemate':
        return 'مفيش نقلات';
      case 'fifty':
        return '٥٠ نقلة';
      case 'threefold':
        return 'تكرار ٣ مرات';
      case 'insufficient':
        return 'قطع مش كفاية';
      default:
        return reason ?? '';
    }
  }

  Widget _boardArea(BoxConstraints cons, bool compact) {
    final barH = compact ? 48.0 : 56.0;
    final gap = compact ? 4.0 : 8.0;
    final bottom = result == null ? 48.0 : 150.0;
    // padding(16) + status pill row(30) + two bars + two gaps + bottom action
    final chrome = 16 + 30 + barH * 2 + gap * 2 + 12 + bottom;
    final raw = [cons.maxWidth - 8, cons.maxHeight - chrome, 560.0].reduce((a, b) => a < b ? a : b);
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final cell = ((raw < 96 ? 96.0 : raw) * dpr / 8).floorToDouble() / dpr;
    return SizedBox.square(dimension: cell * 8, child: _board(cell));
  }

  Widget _movesPanel() {
    final sans = game.sanList;
    if (sans.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: cardDeco(r: 14),
        child: Text('لسه مفيش نقلات — ابدأ اللعب',
            style: TextStyle(color: kTx2.withValues(alpha: .7), fontSize: 12)),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < sans.length; i += 2) {
      final n = i ~/ 2 + 1;
      final w = sans[i];
      final b = i + 1 < sans.length ? sans[i + 1] : '';
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 26, child: Text('$n.', style: TextStyle(color: kTx2.withValues(alpha: .7), fontSize: 12))),
          Expanded(child: Text(w, style: const TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w700))),
          Expanded(child: Text(b, style: TextStyle(color: kTx.withValues(alpha: .85), fontSize: 13))),
        ]),
      ));
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: cardDeco(r: 14),
      child: ListView(reverse: true, children: rows.reversed.toList()),
    );
  }

  Widget _playerRow(String who, bool white, int ms, bool turn) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: cardDeco(r: 14),
        child: Row(children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(9)),
            padding: const EdgeInsets.all(3),
            child: Image.asset('assets/pieces/${white ? 'wK' : 'bK'}.png', fit: BoxFit.contain),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(who,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kTx, fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          Container(
            width: 88,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: turn ? kAmber : const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(10)),
            child: Text(fmt(rem(white)),
                style: TextStyle(
                    color: turn ? const Color(0xFF231A00) : kTx,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ]),
      );

  Widget _board(double cell) {
    final rows = <Widget>[];
    for (var r = 0; r < 8; r++) {
      final cells = <Widget>[];
      for (var c = 0; c < 8; c++) {
        final vi = r * 8 + c;
        final i = flipped ? 63 - vi : vi;
        final dark = ((i ~/ 8) + (i % 8)) % 2 == 1;
        final p = game.at(i);
        final isSel = sel == i;
        final isTarget = selMoves.any((m) => m.to == i);
        cells.add(GestureDetector(
          key: Key('sq_$vi'),
          onTap: () => tap(i),
          child: SizedBox.square(
            dimension: cell,
            child: Container(
              color: isSel
                  ? kLime.withValues(alpha: .55)
                  : dark
                      ? const Color(0xFF7E6BA6)
                      : const Color(0xFFE9E2F7),
              child: Stack(alignment: Alignment.center, children: [
                if (p != 0)
                  FractionallySizedBox(
                    widthFactor: .88,
                    heightFactor: .88,
                    child: RotatedBox(
                      quarterTurns: widget.local && !game.white ? 2 : 0,
                      child: Image.asset(
                        'assets/pieces/${isWhite(p) ? 'w' : 'b'}${String.fromCharCode(p).toUpperCase()}.png',
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                if (isTarget && p == 0)
                  Container(
                      width: cell * .26,
                      height: cell * .26,
                      decoration: const BoxDecoration(color: Color(0x88404040), shape: BoxShape.circle)),
                if (isTarget && p != 0)
                  Container(decoration: BoxDecoration(border: Border.all(color: const Color(0x88404040), width: 3))),
                if (i == lastFrom || i == lastTo) Container(color: kAmber.withValues(alpha: .18)),
              ]),
            ),
          ),
        ));
      }
      rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(mainAxisSize: MainAxisSize.min, children: rows),
      ),
    );
  }
}

/* ------------------------------- bakasa ------------------------------- */
class BakasaPage extends StatefulWidget {
  final BtService bt;
  final String name;
  final Link? link;
  const BakasaPage({super.key, required this.bt, required this.name, this.link});
  @override
  State<BakasaPage> createState() => _BakasaPageState();
}

class _BakasaPageState extends State<BakasaPage> {
  late Bakasa bk;
  String phase = 'lobby';
  int cardIndex = 0;
  bool revealed = false;
  StreamSubscription? sub;
  final List<String> localPlayers = [];

  @override
  void initState() {
    super.initState();
    bk = Bakasa([widget.name]);
    if (widget.link != null) {
      sub = widget.bt.lines(widget.link!).listen(handle);
    }
  }

  void handle(Map<String, dynamic> m) {
    final t = m['t'];
    if (t == 'bk_round') {
      final names = (m['players'] as List).cast<String>();
      setState(() {
        bk = Bakasa(names);
        bk.category = '${m['cat']}';
        bk.word = '${m['word'] ?? ''}';
        bk.outsider = m['outsider'] as int;
        bk.round = m['round'] as int;
        phase = 'cards';
        cardIndex = 0;
        revealed = false;
      });
    } else if (t == 'bk_tally') {
      setState(() {
        final sc = (m['scores'] as Map).cast<String, dynamic>();
        sc.forEach((k, v) => bk.scores[k] = v as int);
        bk.result = '${m['result']}';
        phase = 'result';
      });
    }
  }

  void startRound() {
    final names = [widget.name, 'لاعب ٢', 'لاعب ٣', 'لاعب ٤'];
    bk = Bakasa(names)..newRound();
    if (widget.link != null && widget.link!.host) {
      widget.link!.send({
        't': 'bk_round',
        'players': bk.players,
        'cat': bk.category,
        'word': bk.word,
        'outsider': bk.outsider,
        'round': bk.round,
      });
    }
    setState(() {
      phase = 'cards';
      cardIndex = 0;
      revealed = false;
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بكاسة'), backgroundColor: kBg),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: phase == 'lobby'
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: cardDeco(border: kCoral.withValues(alpha: .35)),
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('بكاسة', style: TextStyle(color: kTx, fontSize: 20, fontWeight: FontWeight.w900)),
                    SizedBox(height: 4),
                    Text('كل واحد يشوف كلمته على موبايله — اللي بره مش بيشوف الكلمة خالص',
                        style: TextStyle(color: kTx2, fontSize: 12, height: 1.7)),
                  ]),
                ),
                const Spacer(),
                bigButton('ابدأ الجولة', color: kCoral, onTap: startRound),
              ])
            : phase == 'cards'
                ? _cardsView()
                : _resultView(),
      ),
    );
  }

  Widget _cardsView() {
    final who = bk.players[cardIndex % bk.players.length];
    final card = bk.cardFor(cardIndex % bk.players.length);
    final out = card == Bakasa.OUTSIDE;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      pill('الفئة: ${bk.category}', kAmber),
      const SizedBox(height: 10),
      Text(who, textAlign: TextAlign.center, style: const TextStyle(color: kTx, fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      const Text('خد التليفون — محدش يبص معاك', textAlign: TextAlign.center, style: TextStyle(color: kTx2, fontSize: 12)),
      const Spacer(),
      GestureDetector(
        onTapDown: (_) => setState(() => revealed = true),
        onTapUp: (_) => setState(() => revealed = false),
        onTapCancel: () => setState(() => revealed = false),
        child: Container(
          height: 210,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0xFF4B2F63), Color(0xFF2C1B3D)]),
            border: Border.all(color: const Color(0x22FFFFFF)),
          ),
          child: Text(
            revealed ? card : 'اضغط وامسك',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: revealed ? (out ? kCoral : kTx) : const Color(0x99FFFFFF),
                fontSize: revealed ? 24 : 14,
                fontWeight: FontWeight.w900),
          ),
        ),
      ),
      const Spacer(),
      bigButton(cardIndex + 1 < bk.players.length ? 'التالي' : 'تمام — بعد كده', color: kCoral, onTap: () {
        setState(() {
          if (cardIndex + 1 < bk.players.length) {
            cardIndex++;
            revealed = false;
          } else {
            phase = 'vote';
          }
        });
      }),
    ]);
  }

  Widget _resultView() {
    final sc = bk.scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(border: kLime.withValues(alpha: .35)),
        child: Column(children: [
          Text(
            bk.result == 'caught' ? 'اللي بره اتكشف!' : 'اللي بره escaped',
            style: const TextStyle(color: kTx, fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text('الكلمة كانت: ${bk.word}', style: const TextStyle(color: kAmber, fontSize: 13, fontWeight: FontWeight.w800)),
        ]),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: ListView(children: [
          for (final e in sc)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: cardDeco(r: 16),
              child: Row(children: [
                Expanded(child: Text(e.key, style: const TextStyle(color: kTx, fontWeight: FontWeight.w800))),
                Text('${e.value}', style: const TextStyle(color: kLime, fontWeight: FontWeight.w900)),
              ]),
            ),
        ]),
      ),
      bigButton('جولة جديدة', color: kCoral, onTap: startRound),
    ]);
  }
}
