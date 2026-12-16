import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chess.dart';
import 'bt.dart';
import 'avatar_picker.dart';
import 'engine.dart';
import 'analysis_page.dart';
import 'analysis_summary.dart';
import 'bakasa_game.dart';
import 'chess_style.dart';
import 'net_download.dart';
import 'net_page.dart';
import 'update_page.dart';
import 'version.dart';

const kBg = Color(0xFF141021), kBg2 = Color(0xFF1B1530), kCard = Color(0xFF221A38);

/// A very slight dark gradient behind the analysis screens: leftover space
/// reads as part of the screen instead of a flat slab of colour.
const kScreenGradient = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF1E1836), Color(0xFF110D1C)],
  ),
);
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
          fontFamily: 'Tajawal',
        ),
        home: const StartGate(),
      );
}

/// The first launch asks for a name and an avatar; after that the app opens
/// straight on the home screen with what was saved.
class StartGate extends StatefulWidget {
  const StartGate({super.key});
  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  bool _ready = false;
  bool _hasProfile = false;

  @override
  void initState() {
    super.initState();
    savedName().then((n) {
      if (!mounted) return;
      setState(() {
        _hasProfile = n.isNotEmpty;
        _ready = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(
          child: SizedBox(
            width: 64,
            height: 64,
            child: Image(image: AssetImage('assets/pieces/wN.png'), fit: BoxFit.contain),
          ),
        ),
      );
    }
    return _hasProfile ? const HomePage() : const AvatarScreen();
  }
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

Widget bigButton(String t, {bool primary = true, VoidCallback? onTap, Color color = kLime}) {
  final enabled = onTap != null;
  final bg = !enabled
      ? const Color(0x14FFFFFF)
      : (primary ? color : const Color(0x14FFFFFF));
  final fg = !enabled
      ? kTx2.withValues(alpha: .55)
      : (primary ? const Color(0xFF12100F) : kTx);
  return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: bg,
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
                style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 15)),
          ),
        ),
      ),
    );
}

/* ------------------------------- home ------------------------------- */
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final bt = BtService();
  String name = '';
  int avatarIndex = 0;
  String? lastMatch;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      setState(() {
        name = p.getString('name') ?? '';
        avatarIndex = (p.getInt('avatar') ?? 0).clamp(0, kAvatars.length - 1);
        lastMatch = p.getString('lastMatch');
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeAskForNet();
      _checkUpdate();
    });
  }

  /// The evaluation network is a one-time download, so ask once at the start
  /// instead of silently failing the first time someone analyses a game.
  bool _updateAvailable = false;

  Future<void> _checkUpdate() async {
    final rel = await fetchLatestRelease();
    if (!mounted || rel == null) return;
    final newer = isNewer(rel.version, kAppVersion);
    if (newer != _updateAvailable) setState(() => _updateAvailable = newer);
  }

  Future<void> _maybeAskForNet() async {
    if (await ensureNet()) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool('netAsked') == true) return;
    await p.setBool('netAsked', true);
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NetDownloadPage()));
  }

  /// Opens the same name + avatar screen the first launch uses, then shows
  /// whatever was saved when it closes.
  Future<void> editProfile() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AvatarScreen(editing: true)));
    if (!mounted) return;
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      name = p.getString('name') ?? name;
      avatarIndex = (p.getInt('avatar') ?? avatarIndex).clamp(0, kAvatars.length - 1);
    });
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
              InkWell(
                key: const Key('home_profile'),
                borderRadius: BorderRadius.circular(99),
                onTap: editProfile,
                child: Row(children: [
                  ClipOval(
                    child: Image.asset('assets/avatars/${kAvatars[avatarIndex]}.png',
                        width: 30, height: 30, fit: BoxFit.cover),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(name.isEmpty ? 'اكتب اسمك' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kLime, fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                ]),
              ),
              const SizedBox(width: 4),
              InkWell(
                key: const Key('home_settings'),
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const UpdatePage()));
                  _checkUpdate();
                },
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
                  child: Stack(children: [
                    const Icon(Icons.settings_outlined, color: kTx2, size: 20),
                    if (_updateAvailable)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: kLime, shape: BoxShape.circle),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 18),
            _gameCard('بكاسة', 'كلمة مخفية · ٤ لـ ٨ لاعبين', 'assets/icons/spy.png', kCoral, () async {
              if (name.isEmpty) return editProfile();
              await Navigator.push(context, MaterialPageRoute(builder: (_) => BakasaGamePage(bt: bt, name: name)));
              setState(() {});
            }),
            const SizedBox(height: 12),
            _gameCard('شطرنج', 'مع اللي حواليك أو على نفس الجهاز', 'assets/pieces/wN.png', kSky, () async {
              if (name.isEmpty) return editProfile();
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ChessModesPage(bt: bt, name: name)));
              setState(() {});
            }),
            const SizedBox(height: 12),
            Expanded(
              child: Column(children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: cardDeco(r: 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.history_rounded, size: 16, color: kAmber),
                      const SizedBox(width: 8),
                      const Text('آخر ماتش', style: TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      if (lastMatch != null)
                        TextButton(
                          onPressed: () => setState(() {}),
                          child: const Text('تحديث', style: TextStyle(color: kTx2, fontSize: 11.5)),
                        ),
                    ]),
                    const SizedBox(height: 6),
                    Text(lastMatch ?? 'لسه مفيش ماتشات — ابدأ واحدة مع اللي حواليك',
                        style: TextStyle(
                            color: lastMatch == null ? kTx2 : kTx,
                            fontSize: lastMatch == null ? 12 : 13,
                            height: 1.5,
                            fontWeight: lastMatch == null ? FontWeight.w400 : FontWeight.w700)),
                  ]),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: cardDeco(r: 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('إزاي تلعب', style: TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    _hintRow(Icons.bluetooth_rounded, 'شغّل البلوتوث، وواحد يعمل أوضة والباقي ينضم'),
                    _hintRow(Icons.wifi_off_rounded, 'مفيش نت ولا حساب — كل حاجة على الجهاز'),
                    _hintRow(Icons.groups_2_outlined, 'بكاسة من ٣ لـ ٨، وشطرنج واحد لواحد'),
                  ]),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: cardDeco(r: 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('ابدأ بسرعة', style: TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: _quick('بكاسة', 'assets/icons/spy.png', kCoral, () async {
                          if (name.isEmpty) return editProfile();
                          await Navigator.push(context,
                              MaterialPageRoute(builder: (_) => BakasaGamePage(bt: bt, name: name)));
                          setState(() {});
                        }),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _quick('شطرنج', 'assets/pieces/wN.png', kSky, () async {
                          if (name.isEmpty) return editProfile();
                          await Navigator.push(context,
                              MaterialPageRoute(builder: (_) => ChessModesPage(bt: bt, name: name)));
                          setState(() {});
                        }),
                      ),
                    ]),
                  ]),
                ),
                const Spacer(),
              ]),
            ),
            bigButton('اسمي: ${name.isEmpty ? '—' : name}', primary: false, onTap: editProfile),
          ]),
        ),
      ),
    );
  }

  Widget _quick(String label, String asset, Color color, VoidCallback onTap) => Material(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            child: Row(children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Image.asset(asset, fit: BoxFit.contain),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800)),
              ),
            ]),
          ),
        ),
      );

  Widget _hintRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 15, color: kTx2),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: kTx2, fontSize: 12, height: 1.5))),
        ]),
      );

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
                : BakasaGamePage(bt: widget.bt, name: widget.name, link: link)),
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
                                    : BakasaGamePage(bt: bt, name: widget.name, link: link)),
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
  int themeIndex = 1;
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
    SharedPreferences.getInstance().then((p) {
      final saved = p.getInt('boardTheme');
      if (mounted && saved != null && saved >= 0 && saved < kBoardThemes.length) {
        setState(() => themeIndex = saved);
      }
    });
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
    if (!await ensureNet()) {
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const NetDownloadPage()));
      if (!await netReady()) return;
    }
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
        MaterialPageRoute(builder: (_) => AnalysisSummaryPage(moves: moves, sans: sans, whiteAtBottom: true)));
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
      backgroundColor: ChessPalette.bg,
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
                const SizedBox(width: 6),
                _themeButton(),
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

  Widget _swatch(BoardTheme t, {double s = 9}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: s, height: s, color: t.light),
        Container(width: s, height: s, color: t.dark),
      ]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: s, height: s, color: t.dark),
        Container(width: s, height: s, color: t.light),
      ]),
    ]);
  }

  Widget _themeButton() {
    final t = kBoardThemes[themeIndex];
    return InkWell(
      key: const Key('theme_btn'),
      borderRadius: BorderRadius.circular(8),
      onTap: _pickTheme,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: ChessPalette.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: _swatch(t),
      ),
    );
  }

  Future<void> _pickTheme() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: ChessPalette.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('شكل الرقعة', style: TextStyle(color: ChessPalette.text, fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 12),
            for (var i = 0; i < kBoardThemes.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(context, i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: i == themeIndex ? ChessPalette.green.withValues(alpha: .16) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: i == themeIndex ? ChessPalette.green : Colors.white24),
                    ),
                    child: Row(children: [
                      _swatch(kBoardThemes[i], s: 15),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(kBoardThemes[i].name,
                            style: const TextStyle(color: ChessPalette.text, fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      if (i == themeIndex)
                        Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(color: ChessPalette.green, shape: BoxShape.circle),
                        ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (picked == null) return;
    setState(() => themeIndex = picked);
    final p = await SharedPreferences.getInstance();
    await p.setInt('boardTheme', picked);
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
    const panelDeco = BoxDecoration(color: ChessPalette.moveStrip, borderRadius: BorderRadius.all(Radius.circular(10)));
    if (sans.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: panelDeco,
        child: Text('لسه مفيش نقلات — ابدأ اللعب',
            style: TextStyle(color: ChessPalette.textDim.withValues(alpha: .8), fontSize: 12)),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < sans.length; i += 2) {
      final n = i ~/ 2 + 1;
      final w = sans[i];
      final b = i + 1 < sans.length ? sans[i + 1] : '';
      final last = i == sans.length - 1 || i + 1 == sans.length - 1;
      rows.add(Container(
        color: last ? const Color(0x1FFFFFFF) : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        child: Row(children: [
          SizedBox(width: 26, child: Text('$n.', style: const TextStyle(color: ChessPalette.textDim, fontSize: 12))),
          Expanded(
              child: Text(w,
                  style: const TextStyle(color: ChessPalette.text, fontSize: 13, fontWeight: FontWeight.w700))),
          Expanded(child: Text(b, style: const TextStyle(color: ChessPalette.text, fontSize: 13))),
        ]),
      ));
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: panelDeco,
      child: ListView(reverse: true, children: rows.reversed.toList()),
    );
  }

  Widget _playerRow(String who, bool white, int ms, bool turn) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: ChessPalette.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(9)),
            padding: const EdgeInsets.all(3),
            child: Image.asset('assets/pieces/${white ? 'wK' : 'bK'}.png', fit: BoxFit.contain),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(who,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: ChessPalette.text, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          const SizedBox(width: 6),
          Container(
            width: 140,
            height: 40,
            padding: const EdgeInsets.only(left: 8, right: 10),
            decoration: BoxDecoration(
              color: turn ? ChessPalette.text : ChessPalette.bg,
              borderRadius: BorderRadius.circular(3),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.access_time,
                    size: 14, color: turn ? const Color(0x99262421) : ChessPalette.textDim),
                const SizedBox(width: 6),
                Text(fmt(rem(white)),
                    style: TextStyle(
                        color: turn ? ChessPalette.bg : ChessPalette.text,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()])),
              ]),
            ),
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
                  ? ChessPalette.green.withValues(alpha: .55)
                  : dark
                      ? kBoardThemes[themeIndex].dark
                      : kBoardThemes[themeIndex].light,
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
                if (r == 7)
                  Positioned(
                    right: cell * .05,
                    bottom: cell * .02,
                    child: Text(
                      String.fromCharCode(97 + (i % 8)),
                      style: TextStyle(
                        fontSize: cell * 8 * .028,
                        fontWeight: FontWeight.w600,
                        height: 1,
                        color: dark ? kBoardThemes[themeIndex].light : kBoardThemes[themeIndex].dark,
                      ),
                    ),
                  ),
                if (c == 0)
                  Positioned(
                    left: cell * .05,
                    top: cell * .02,
                    child: Text(
                      '${8 - (i ~/ 8)}',
                      style: TextStyle(
                        fontSize: cell * 8 * .028,
                        fontWeight: FontWeight.w600,
                        height: 1,
                        color: dark ? kBoardThemes[themeIndex].light : kBoardThemes[themeIndex].dark,
                      ),
                    ),
                  ),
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
