import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// The Stockfish evaluation network is not shipped inside the APK (it is
/// ~132 MB); it is downloaded once, kept in the app's own folder, and reused by
/// every later update.
const String kNetFileName = 'nn-f12a5c2e781c.nnue';
const String kNetUrl =
    'https://github.com/Abanoub-Nassif/shalla-games/releases/download/engine-net-1/$kNetFileName';

/// Where the network file lives on this device.
Future<Directory> engineDir() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}/engine');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

Future<File> netFile() async => File('${(await engineDir()).path}/$kNetFileName');

Future<bool> netReady() async {
  try {
    final f = await netFile();
    if (!await f.exists()) return false;
    final len = await f.length();
    return len > 1000000; // a real network, not a failed partial file
  } catch (_) {
    return false;
  }
}

/// The full install ships the network inside the APK; copy it into the app's
/// own folder once (streamed natively, so a 132 MB file never sits in memory).
Future<bool> ensureNet() async {
  if (await netReady()) return true;
  try {
    final target = await netFile();
    final n = await const MethodChannel('shalla/bt').invokeMethod<int>('copyAsset', {
      'asset': 'assets/engine/$kNetFileName',
      'path': target.path,
    });
    if (n == null || n <= 1000000) return false;
    return await netReady();
  } catch (_) {
    return false;
  }
}

class DownloadState {
  final int received;
  final int total;
  final bool done;
  final String? error;
  final double bytesPerSecond;
  const DownloadState({
    this.received = 0,
    this.total = 0,
    this.done = false,
    this.error,
    this.bytesPerSecond = 0,
  });

  double get progress => total <= 0 ? 0 : (received / total).clamp(0.0, 1.0);
  int get percent => (progress * 100).round();
}

/// One download at a time, kept alive while the app runs so leaving the screen
/// does not cancel it.
class DownloadManager extends ChangeNotifier {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  DownloadState state = const DownloadState();
  Future<bool>? _running;
  HttpClient? _client;

  bool get busy => _running != null;

  Future<bool> download(Uri url, File target, {int expectBytes = 0}) {
    final cur = _running;
    if (cur != null) return cur;
    final fut = _download(url, target, expectBytes);
    _running = fut;
    notifyListeners();
    fut.whenComplete(() {
      _running = null;
      notifyListeners();
    });
    return fut;
  }

  void cancel() {
    _client?.close(force: true);
    _client = null;
  }

  Future<bool> _download(Uri url, File target, int expectBytes) async {
    final client = HttpClient();
    _client = client;
    final tmp = File('${target.path}.part');
    IOSink? sink;
    try {
      state = DownloadState(total: expectBytes);
      notifyListeners();
      final req = await client.getUrl(url);
      req.followRedirects = true;
      final res = await req.close();
      if (res.statusCode != 200) {
        state = DownloadState(error: 'HTTP ${res.statusCode}');
        notifyListeners();
        return false;
      }
      final total = res.contentLength > 0 ? res.contentLength : expectBytes;
      sink = tmp.openWrite();
      var received = 0;
      final started = DateTime.now();
      state = DownloadState(total: total);
      notifyListeners();
      await for (final chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        final secs = DateTime.now().difference(started).inMilliseconds / 1000.0;
        state = DownloadState(
          received: received,
          total: total,
          bytesPerSecond: secs <= 0 ? 0 : received / secs,
        );
        notifyListeners();
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (await tmp.exists()) {
        if (await target.exists()) await target.delete();
        await tmp.rename(target.path);
      }
      final ok = await netReady();
      state = DownloadState(received: received, total: total, done: ok, error: ok ? null : 'ملف ناقص');
      notifyListeners();
      return ok;
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      state = DownloadState(error: '$e');
      notifyListeners();
      return false;
    } finally {
      client.close(force: true);
      _client = null;
    }
  }
}

String fmtBytes(int b) {
  if (b >= 1024 * 1024 * 1024) return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(1)} جيجا';
  if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} ميجا';
  if (b >= 1024) return '${(b / 1024).toStringAsFixed(0)} كيلو';
  return '$b بايت';
}
