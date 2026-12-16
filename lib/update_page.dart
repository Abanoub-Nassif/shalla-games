import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart' show kBg, kLime, kTx, kTx2, bigButton, cardDeco;
import 'avatar_picker.dart' show kAvatars, AvatarScreen;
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

/// True when this phone runs 64-bit code, so the update must be the arm64
/// build. Handing a 64-bit phone the 32-bit-only APK installs fine and then
/// dies on the first launch, which is exactly the bug v1.3.3 fixes.
Future<bool> deviceIs64Bit() async {
  try {
    // The bitness this app is running as, not what the chip could do: the
    // update has to keep running exactly the way the app runs now.
    final v = await const MethodChannel('shalla/bt').invokeMethod<bool>('is64Bit');
    return v ?? false;
  } catch (_) {
    return false;
  }
}

/// The APK in a release that fits this device. Releases before v1.3.3 carried
/// one unsuffixed APK, and that still counts as a match.
Map<dynamic, dynamic>? pickApkAsset(List<dynamic> assets, bool is64) {
  Map<dynamic, dynamic>? unsuffixed;
  Map<dynamic, dynamic>? exact;
  Map<dynamic, dynamic>? universal;
  for (final a in assets) {
    if (a is! Map) continue;
    final name = '${a['name'] ?? ''}'.toLowerCase();
    if (!name.endsWith('.apk')) continue;
    // The build that matches this phone: it is the small one (~20 MB), and an
    // update should not pull 37 MB when 20 does the job. The universal build
    // (both ABIs, the one shared with friends) is only the fallback for a
    // release that has no build for this phone.
    if (name.contains('universal')) {
      universal ??= a;
      continue;
    }
    final arm64 = name.contains('arm64') || name.contains('aarch64');
    final arm32 = name.contains('armv7') || name.contains('armeabi');
    if (is64 && arm64) exact ??= a;
    if (!is64 && arm32) exact ??= a;
    if (!arm64 && !arm32) unsuffixed ??= a;
  }
  return exact ?? universal ?? unsuffixed;
}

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
    final is64 = await deviceIs64Bit();
    for (final r in list) {
      if (r is! Map) continue;
      if (r['prerelease'] == true || r['draft'] == true) continue;
      final assets = r['assets'];
      if (assets is! List) continue;
      final a = pickApkAsset(assets, is64);
      if (a == null) continue;
      return ReleaseInfo(
        tag: '${r['tag_name'] ?? ''}',
        notes: '${r['body'] ?? ''}',
        apkUrl: '${a['browser_download_url'] ?? ''}',
        size: (a['size'] is int) ? a['size'] as int : 0,
      );
    }
  } catch (_) {}
  return null;
}

/// The APK for one release, named after that release. A single fixed
/// `update.apk` meant an older download could still be on disk, and the
/// installer opened that file: the phone installed the previous version while
/// the screen said the new one.
Future<File> updateTarget(String version) async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/updates');
  if (!await dir.exists()) await dir.create(recursive: true);
  return File('${dir.path}/shalla-$version.apk');
}

/// Removes every other APK (and any half-finished .part) from the updates
/// folder, so the only file the installer can be handed is this release's.
Future<void> cleanUpdates(String keepPath) async {
  try {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/updates');
    if (!await dir.exists()) return;
    await for (final e in dir.list()) {
      if (e is! File || e.path == keepPath) continue;
      final n = e.path.split('/').last.toLowerCase();
      if (!n.endsWith('.apk') && !n.endsWith('.part')) continue;
      try {
        await e.delete();
      } catch (_) {}
    }
  } catch (_) {}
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
  String _pname = '';
  int _pavatar = 0;
  /// A finished download that is still on disk. Kept in prefs so a failed
  /// install (out of space, cancelled) can be retried without downloading the
  /// whole APK again.
  bool _ready = false;
  String? _readyTag;

  @override
  void initState() {
    super.initState();
    _dm.addListener(_tick);
    _loadProfile();
    _resumeRunningDownload();
    _syncReady();
    _check();
  }

  /// If the service is still downloading, show its progress instead of
  /// pretending nothing is happening.
  Future<void> _rememberReady(String tag, File file) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('updateReadyTag', tag);
    await p.setString('updateReadyPath', file.path);
    await p.setInt('updateReadyBytes', await file.length());
    if (!mounted) return;
    setState(() {
      _ready = true;
      _readyTag = tag;
    });
  }

  /// Picks up an APK that is already downloaded, but only when it is exactly
  /// the release this screen is offering. A file left over from an earlier
  /// update is deleted here, otherwise «تثبيت» would install that older build.
  Future<void> _syncReady() async {
    final rel = _rel;
    try {
      final p = await SharedPreferences.getInstance();
      final tag = p.getString('updateReadyTag');
      final path = p.getString('updateReadyPath');
      var ready = false;
      if (rel != null && tag == rel.version && path != null) {
        final f = File(path);
        ready = await f.exists() && await f.length() > 1000000;
      }
      // Only once the release is known: before that we cannot tell stale from current.
      if (!ready && rel != null && tag != null && tag != rel.version) {
        await p.remove('updateReadyTag');
        await p.remove('updateReadyPath');
        await p.remove('updateReadyBytes');
        if (path != null) {
          try {
            final f = File(path);
            if (await f.exists()) await f.delete();
          } catch (_) {}
        }
      }
      if (!mounted) return;
      setState(() {
        _ready = ready;
        _readyTag = ready ? tag : null;
      });
    } catch (_) {}
  }

  Future<void> _openReleasePage() async {
    try {
      await const MethodChannel('shalla/bt').invokeMethod('openUrl', {'url': '$kRepoApi/releases/latest'});
    } catch (_) {}
  }

  Future<void> _resumeRunningDownload() async {
    final running = await _dm.attachIfRunning();
    if (!mounted) return;
    if (running) {
      setState(() {
        _started = true;
        _installMsg = _dm.state.done ? null : 'التحميل شغال في الخلفية';
      });
      if (_dm.state.done) await _syncReady();
    }
  }

  Future<void> _loadProfile() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _pname = p.getString('name') ?? '';
        _pavatar = (p.getInt('avatar') ?? 0).clamp(0, kAvatars.length - 1);
      });
    } catch (_) {
      // the profile card is a convenience; the update itself still works
    }
  }

  Future<void> _editProfile() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const AvatarScreen(editing: true)));
    await _loadProfile();
  }

  Widget _profileCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: cardDeco(r: 18),
        child: Row(children: [
          ClipOval(
            child: Image.asset('assets/avatars/${kAvatars[_pavatar]}.png', width: 42, height: 42, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('بياناتك', style: TextStyle(color: kTx2, fontSize: 11.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(_pname.isEmpty ? 'من غير اسم' : _pname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: kTx, fontSize: 15, fontWeight: FontWeight.w900)),
            ]),
          ),
          TextButton(
            key: const Key('settings_profile_edit'),
            onPressed: _editProfile,
            child: const Text('تغيير', style: TextStyle(color: kLime, fontWeight: FontWeight.w800)),
          ),
        ]),
      );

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
    await _syncReady();
    if (widget.autoStart && r != null && isNewer(r.version, kAppVersion)) await _start();
  }

  Future<int?> _freeBytes() async {
    try {
      return await const MethodChannel('shalla/bt').invokeMethod<int>('freeBytes');
    } catch (_) {
      return null;
    }
  }

  Future<void> _start() async {
    final rel = _rel;
    if (rel == null) return;
    final free = await _freeBytes();
    final need = rel.size + 60 * 1024 * 1024;
    if (free != null && free > 0 && free < need) {
      setState(() => _installMsg =
          'المساحة مش كفاية. التحديث محتاج ${fmtBytes(rel.size)} وكمان مساحة للتثبيت. '
          'فضّي ${fmtBytes(need - free)} وجرّب تاني.');
      return;
    }
    setState(() {
      _started = true;
      _installMsg = null;
    });
    final target = await updateTarget(rel.version);
    await cleanUpdates(target.path);
    // Runs in an Android foreground service: the download keeps going when the
    // app is in the background or closed, with a progress notification.
    await _dm.downloadApk(Uri.parse(rel.apkUrl), target, expectBytes: rel.size);
    if (!mounted) return;
    // The service reports which file it actually wrote; only that file counts.
    if (_dm.state.done && (_dm.state.path.isEmpty || _dm.state.path == target.path)) {
      await _rememberReady(rel.version, target);
      if (!mounted) return;
      setState(() {});
    }
  }

  Future<void> _install() async {
    final rel = _rel;
    if (rel == null) {
      setState(() => _installMsg = 'مش عارف النسخة المطلوبة. دوس «جرّب تاني» فوق.');
      return;
    }
    final target = await updateTarget(rel.version);
    try {
      if (!await target.exists() || await target.length() < 1000000) {
        setState(() {
          _ready = false;
          _readyTag = null;
          _installMsg = 'ملف النسخة ${rel.version} مش موجود. هننزّله تاني.';
        });
        await _start();
        return;
      }
      final can = await const MethodChannel('shalla/bt').invokeMethod<bool>('canInstall');
      if (can == false) {
        setState(() => _installMsg = 'فعّل «تثبيت تطبيقات مجهولة» للعبة، وبعدين دوس تثبيت تاني');
        await const MethodChannel('shalla/bt').invokeMethod('installSettings');
        return;
      }
      await const MethodChannel('shalla/bt')
          .invokeMethod('installApk', {'path': target.path, 'version': rel.version});
      setState(() {
        _installed = true;
        _installMsg = 'هيتفتح مثبّت أندرويد على نسخة ${rel.version}. '
            'لو المثبّت قال «لم يتم التثبيت» (مساحة مثلًا)، فضّي شوية ودوس تثبيت تاني — '
            'الملف محفوظ ومش هينزل من الأول.';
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
            child: Text(s.done && _ready ? 'التحديث جاهز' : 'بننزّل التحديث…',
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
      _profileCard(),
      const SizedBox(height: 12),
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
    if (_ready) {
      action = bigButton('تثبيت', onTap: _install);
    } else if (hasUpdate && !s.done) {
      action = bigButton(_started ? 'بننزّل… ${s.percent}%' : 'حدّث (${fmtBytes(rel.size)})',
          onTap: _started ? null : _start);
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
        // The whole page scrolls above a fixed action bar. Before this the tall
        // layout squeezed the steps card into the leftover space, so on a phone
        // with the profile card, the release notes and the progress card the
        // steps ran under the button and the texts drew on top of each other.
        child: Column(children: [
          Expanded(
            child: SingleChildScrollView(
              // Extra room at the bottom while the «اللي هيتثبت» line sits above
              // the button, so the last step card never slides under it.
              padding: EdgeInsets.fromLTRB(16, 12, 16, _ready ? 46 : 16),
              child: Column(children: [
                cards,
                const SizedBox(height: 12),
                _stepsCard(),
              ]),
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: kBg,
              border: Border(top: BorderSide(color: Color(0x14FFFFFF))),
            ),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(children: [
              if (_ready && _readyTag != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('اللي هيتثبت: $_readyTag',
                      key: const Key('install_version_label'),
                      style: const TextStyle(color: kLime, fontSize: 12.5, fontWeight: FontWeight.w800)),
                ),
              action,
              if (_ready)
                TextButton(
                  key: const Key('other_build_link'),
                  onPressed: _openReleasePage,
                  child: const Text('مش راضي يتثبت؟ نزّل النسخة التانية',
                      style: TextStyle(color: kTx2, fontSize: 11.5)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
