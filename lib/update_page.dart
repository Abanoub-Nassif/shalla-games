import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'main.dart' show kBg, kLime, kTx, kTx2, bigButton, cardDeco;
import 'net_download.dart' show DownloadManager, fmtBytes;
import 'version.dart';

class ReleaseInfo {
  final String tag;
  final String notes;
  final String apkUrl;
  final int size;
  const ReleaseInfo({required this.tag, required this.notes, required this.apkUrl, required this.size});

  String get version => tag.replaceFirst('v', '');
}

int versionCode(String v) {
  final parts = v.split('.').map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0).toList();
  while (parts.length < 3) {
    parts.add(0);
  }
  return parts[0] * 10000 + parts[1] * 100 + parts[2];
}

bool isNewer(String remote, String current) => versionCode(remote) > versionCode(current);

/// Reads the newest published release with an APK attached.
Future<ReleaseInfo?> fetchLatestRelease() async {
  try {
    final client = HttpClient();
    final req = await client.getUrl(Uri.parse('$kRepoApi/releases?per_page=10'));
    req.headers.set('Accept', 'application/vnd.github+json');
    req.headers.set('User-Agent', 'shalla-games');
    final res = await req.close();
    if (res.statusCode != 200) {
      client.close();
      return null;
    }
    final body = await res.transform(utf8.decoder).join();
    client.close();
    final list = jsonDecode(body);
    if (list is! List) return null;
    for (final r in list) {
      if (r is! Map) continue;
      if (r['prerelease'] == true || r['draft'] == true) continue;
      final assets = r['assets'];
      if (assets is! List) continue;
      for (final a in assets) {
        if (a is! Map) continue;
        final name = '${a['name'] ?? ''}';
        if (!name.endsWith('.apk')) continue;
        return ReleaseInfo(
          tag: '${r['tag_name'] ?? ''}',
          notes: '${r['body'] ?? ''}',
          apkUrl: '${a['browser_download_url'] ?? ''}',
          size: (a['size'] is int) ? a['size'] as int : 0,
        );
      }
    }
  } catch (_) {}
  return null;
}

Future<File> updateTarget() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/updates');
  if (!await dir.exists()) await dir.create(recursive: true);
  return File('${dir.path}/update.apk');
}

Widget _step(int n, String title, String state, bool active) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? kLime : const Color(0x14FFFFFF),
            shape: BoxShape.circle,
          ),
          child: Text('$n',
              style: TextStyle(
                  color: active ? const Color(0xFF12100F) : kTx2,
                  fontSize: 11,
                  fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w700))),
        Text(state, style: TextStyle(color: active ? kLime : kTx2, fontSize: 11.5)),
      ]),
    );

Widget _line(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 6,
          height: 6,
          margin: const EdgeInsets.only(top: 6),
          decoration: const BoxDecoration(color: kLime, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(t, style: const TextStyle(color: kTx2, fontSize: 12.5, height: 1.5))),
      ]),
    );

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key, this.autoStart = false, this.demoRelease});
  final bool autoStart;
  /// Only for renders/tests: a fixed release instead of the live one.
  final ReleaseInfo? demoRelease;
  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  final _dm = DownloadManager.instance;
  ReleaseInfo? _rel;
  bool _loading = true;
  bool _started = false;
  bool _installed = false;
  String? _installMsg;

  @override
  void initState() {
    super.initState();
    _dm.addListener(_tick);
    _check();
  }

  @override
  void dispose() {
    _dm.removeListener(_tick);
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  Future<void> _check() async {
    final r = widget.demoRelease ?? await fetchLatestRelease();
    if (!mounted) return;
    setState(() {
      _rel = r;
      _loading = false;
    });
    if (widget.autoStart && r != null && isNewer(r.version, kAppVersion)) await _start();
  }

  Future<void> _start() async {
    final rel = _rel;
    if (rel == null) return;
    setState(() {
      _started = true;
      _installMsg = null;
    });
    final target = await updateTarget();
    final ok = await _dm.download(Uri.parse(rel.apkUrl), target);
    if (!mounted) return;
    if (ok) {
      try {
        await const MethodChannel('shalla/bt').invokeMethod('notify', {
          'title': 'الشلة جيمز',
          'body': 'التحديث نزل خلاص، دوس تثبيت',
        });
      } catch (_) {}
    }
  }

  Future<void> _install() async {
    final target = await updateTarget();
    try {
      final can = await const MethodChannel('shalla/bt').invokeMethod<bool>('canInstall');
      if (can == false) {
        setState(() => _installMsg = 'فعّل «تثبيت تطبيقات مجهولة» للعبة، وبعدين دوس تثبيت تاني');
        await const MethodChannel('shalla/bt').invokeMethod('installSettings');
        return;
      }
      await const MethodChannel('shalla/bt').invokeMethod('installApk', {'path': target.path});
      setState(() {
        _installed = true;
        _installMsg = 'لو المثبّت سألك، دوس تثبيت';
      });
    } catch (e) {
      setState(() => _installMsg = 'مقدرتش أفتح المثبّت: $e');
    }
  }

  Widget _versionCard() {
    final rel = _rel;
    final hasUpdate = rel != null && isNewer(rel.version, kAppVersion);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: cardDeco(r: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('نسختك: $kAppVersion',
                style: const TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          if (hasUpdate)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration:
                  BoxDecoration(color: kLime.withValues(alpha: .18), borderRadius: BorderRadius.circular(999)),
              child: const Text('فيه تحديث',
                  style: TextStyle(color: kLime, fontSize: 11.5, fontWeight: FontWeight.w800)),
            ),
        ]),
        if (_loading) ...[
          const SizedBox(height: 10),
          const Text('بندوّر على آخر نسخة…', style: TextStyle(color: kTx2, fontSize: 12.5)),
        ] else if (rel == null) ...[
          const SizedBox(height: 10),
          const Text('مقدرتش أوصل لجيتهاب. جرّب تاني لما النت يرجع.',
              style: TextStyle(color: kTx2, fontSize: 12.5)),
        ] else if (!hasUpdate) ...[
          const SizedBox(height: 10),
          Text('إنت على آخر نسخة ($kAppVersion).', style: const TextStyle(color: kTx2, fontSize: 12.5)),
        ] else ...[
          const SizedBox(height: 12),
          Text('النسخة الجديدة: ${rel.version}',
              style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('حجم التحميل: ${fmtBytes(rel.size)}', style: const TextStyle(color: kTx2, fontSize: 12.5)),
          if (rel.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('الجديد في النسخة',
                style: TextStyle(color: kLime, fontSize: 12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              rel.notes.trim().split('\n').where((l) => l.trim().isNotEmpty).take(3).join('\n'),
              style: const TextStyle(color: kTx2, fontSize: 12.5, height: 1.6),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _progressCard() {
    final s = _dm.state;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: cardDeco(r: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(s.done ? 'التحديث جاهز' : 'بننزّل التحديث…',
                style: const TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          Text('${s.percent}%',
              style: const TextStyle(color: kLime, fontSize: 16, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: s.total > 0 ? s.progress : null,
            minHeight: 10,
            backgroundColor: const Color(0x1AFFFFFF),
            valueColor: const AlwaysStoppedAnimation<Color>(kLime),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          s.done
              ? 'تقدر تقفل الشاشة وتكمّل، الملف محفوظ'
              : '${fmtBytes(s.received)} من ${fmtBytes(s.total)}'
                  '${s.bytesPerSecond > 0 ? ' · ${fmtBytes(s.bytesPerSecond.round())}/ث' : ''}',
          style: const TextStyle(color: kTx2, fontSize: 12),
        ),
        if (s.error != null) ...[
          const SizedBox(height: 8),
          Text('حصلت مشكلة: ${s.error}',
              style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12)),
        ],
      ]),
    );
  }

  Widget _beforeCard() => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: cardDeco(r: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('قبل ما تحدّث',
              style: TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          _line('التحميل بيكمل لو قفلت الشاشة أو خرجت من التطبيق'),
          _line('التثبيت بيقفل التطبيق ثانية ويرجع يفتح'),
          _line('بياناتك (اسمك، أفاتارك، الشبكة) مش بتتمسح'),
        ]),
      );

  Widget _stepsCard() {
    final s = _dm.state;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: cardDeco(r: 18),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('خطوات التحديث',
            style: TextStyle(color: kTx, fontSize: 13, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        _step(1, 'التحميل', _started ? (s.done ? 'خلص' : 'شغّال ${s.percent}%') : 'لسه', _started),
        _step(2, 'التثبيت', _installed ? 'اتفتح المثبّت' : (s.done ? 'جاهز' : 'مستني التحميل'), s.done),
        _step(3, 'افتح اللعبة', _installed ? 'كمّل من مكانك' : 'آخر خطوة', _installed),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _dm.state;
    final rel = _rel;
    final hasUpdate = rel != null && isNewer(rel.version, kAppVersion);
    final cards = Column(children: [
      _versionCard(),
      if (_started || s.received > 0) _progressCard(),
      if (hasUpdate || _started) _beforeCard(),
      if (_installMsg != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_installMsg!, style: const TextStyle(color: kTx2, fontSize: 12)),
        ),
    ]);
    final Widget action;
    if (hasUpdate && !s.done) {
      action = bigButton(_started ? 'بننزّل… ${s.percent}%' : 'حدّث (${fmtBytes(rel.size)})',
          onTap: _started ? null : _start);
    } else if (s.done) {
      action = bigButton(_installed ? 'اتفتح المثبّت' : 'تثبيت', onTap: _installed ? null : _install);
    } else if (rel == null) {
      action = bigButton('جرّب تاني', onTap: () {
        setState(() => _loading = true);
        _check();
      });
    } else {
      action = bigButton('تمام', onTap: () => Navigator.pop(context));
    }
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(backgroundColor: kBg, title: const Text('التحديثات')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: LayoutBuilder(builder: (ctx, cons) {
            final tall = cons.maxHeight >= 620;
            if (!tall) {
              return Column(children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(children: [cards, const SizedBox(height: 12), _stepsCard()]),
                  ),
                ),
                action,
              ]);
            }
            return Column(children: [
              cards,
              const SizedBox(height: 12),
              Expanded(child: _stepsCard()),
              action,
            ]);
          }),
        ),
      ),
    );
  }
}
