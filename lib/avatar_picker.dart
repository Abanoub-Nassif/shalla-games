import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

const kAvatars = <String>[
  'cat', 'fox', 'owl', 'robot', 'ghost', 'astro',
  'knight', 'rocket', 'cactus', 'crown', 'moon', 'dice'
];
const kAvatarNames = <String>[
  'قطة', 'تعلب', 'بومة', 'روبوت', 'شبح', 'رائد',
  'فارس', 'صاروخ', 'صبّار', 'تاج', 'قمر', 'زهر'
];

/// The avatar the player picked, kept in prefs so every screen and every later
/// launch shows the same one.
Future<int> savedAvatarIndex() async {
  try {
    final p = await SharedPreferences.getInstance();
    final a = p.getInt('avatar') ?? 0;
    return a.clamp(0, kAvatars.length - 1);
  } catch (_) {
    return 0;
  }
}

/// The name the player saved on the first run. Empty means there is no profile
/// yet, so the app has to ask for one.
Future<String> savedName() async {
  try {
    final p = await SharedPreferences.getInstance();
    return (p.getString('name') ?? '').trim();
  } catch (_) {
    return '';
  }
}

/// First run: pick a name and an avatar. From the settings it opens in editing
/// mode, saves the same two values and comes back instead of opening home.
class AvatarScreen extends StatefulWidget {
  const AvatarScreen({super.key, this.editing = false});
  final bool editing;
  @override
  State<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<AvatarScreen> {
  final _pc = PageController(viewportFraction: .34, initialPage: 0);
  final _nameC = TextEditingController();
  int _i = 0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final a = p.getInt('avatar') ?? 0;
      setState(() {
        _i = a.clamp(0, kAvatars.length - 1);
        _nameC.text = p.getString('name') ?? '';
        _loaded = true;
      });
      if (_pc.hasClients) _pc.jumpToPage(_i);
    });
  }

  @override
  void dispose() {
    _pc.dispose();
    _nameC.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final n = _nameC.text.trim();
    if (n.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب اسمك الأول')));
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString('name', n);
    await p.setInt('avatar', _i);
    if (!mounted) return;
    if (widget.editing) {
      Navigator.pop(context, true);
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomePage()));
  }

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.of(context).viewInsets.bottom;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(0, 0, 0, 16 + kb),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Row(children: [
                    if (widget.editing)
                      IconButton(
                        key: const Key('profile_back'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_forward, color: kTx2, size: 20),
                      ),
                    Text(widget.editing ? 'بياناتك' : 'الشلة جيمز',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kTx2)),
                    const Spacer(),
                    Text('سوايب ←', style: TextStyle(fontSize: 11, color: kTx2.withValues(alpha: .8))),
                  ]),
                ),
                const SizedBox(height: 14),
                const Text('اختار شكلك', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: kTx)),
                const SizedBox(height: 4),
                Text('اللي في النص هو اختيارك', style: TextStyle(fontSize: 12.5, color: kTx2.withValues(alpha: .9))),
                const SizedBox(height: 10),
                SizedBox(
                  height: 196,
                  child: PageView.builder(
                    controller: _pc,
                    itemCount: kAvatars.length,
                    onPageChanged: (v) => setState(() => _i = v),
                    itemBuilder: (_, i) {
                      final d = (i - _i).abs();
                      final center = d == 0;
                      final sc = center ? 1.0 : (d == 1 ? .52 : .38);
                      final op = center ? 1.0 : (d == 1 ? .45 : .25);
                      return Center(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: _loaded ? op : 0,
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 180),
                            scale: sc,
                            child: Image.asset('assets/avatars/${kAvatars[i]}.png', width: 176, height: 176, fit: BoxFit.contain),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 4),
                Text(kAvatarNames[_i], style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: kLime)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(kAvatars.length, (i) {
                    final on = i == _i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: on ? 16 : 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: on ? kLime : Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: cardDeco(),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('شكلك بيظهر لأصحابك في اللعبة',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: kTx)),
                          const SizedBox(height: 2),
                          Text('تقدر تغيره في أي وقت',
                              style: TextStyle(fontSize: 11, color: kTx2.withValues(alpha: .9))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: kLime.withValues(alpha: .16), shape: BoxShape.circle),
                        child: const Icon(Icons.star_rounded, size: 17, color: kLime),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text('اسمك', style: TextStyle(fontSize: 12, color: kTx2.withValues(alpha: .9))),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  child: TextField(
                    controller: _nameC,
                    textAlign: TextAlign.right,
                    maxLength: 14,
                    scrollPadding: const EdgeInsets.only(bottom: 120),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _go(),
                    style: const TextStyle(color: kTx, fontWeight: FontWeight.w800),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'اكتب اسمك',
                      hintStyle: TextStyle(color: kTx2.withValues(alpha: .7)),
                      filled: true,
                      fillColor: kCard,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: kLine)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: kLine)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: kLime)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: bigButton(widget.editing ? 'حفظ' : 'يلا بينا', onTap: _go),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
