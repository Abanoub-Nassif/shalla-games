import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'net_download.dart';

/// Result of one Stockfish search, in centipawns from the side to move.
class EngineEval {
  final int? cp;
  final int? mate;
  final int? depth;
  final String best;
  const EngineEval({this.cp, this.mate, this.depth, this.best = ''});

  /// Score from White's point of view, in centipawns (mate mapped to ±10000).
  int whiteCp(bool whiteToMove) {
    if (mate != null) {
      final m = mate!;
      final v = m == 0 ? 0 : (m > 0 ? 10000 - m * 10 : -10000 - m * 10);
      return whiteToMove ? v : -v;
    }
    final c = cp ?? 0;
    return whiteToMove ? c : -c;
  }
}

/// Runs the bundled Stockfish binary (shipped as libstockfish.so and executed
/// from the app's native library directory) over the UCI protocol.
class StockfishEngine {
  StockfishEngine._(this._p) {
    _p.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(_onLine);
  }

  final Process _p;
  String? _lastInfo;
  Completer<String>? _best;
  Completer<void>? _ready;

  static StockfishEngine? _instance;

  static Future<StockfishEngine> instance() async {
    final cur = _instance;
    if (cur != null) return cur;
    return _instance = await start();
  }

  static Future<StockfishEngine> start() async {
    const ch = MethodChannel('shalla/bt');
    final dir = await ch.invokeMethod<String>('nativeLibDir');
    if (dir == null || dir.isEmpty) throw StateError('no native lib dir');
    final p = await Process.start('$dir/libstockfish.so', const <String>[], workingDirectory: dir);
    final e = StockfishEngine._(p);
    e._send('uci');
    await e._awaitReady();
    // The evaluation network is downloaded once and kept outside the APK.
    final net = await netFile();
    if (await net.exists()) {
      e._send('setoption name EvalFile value ${net.path}');
    }
    e._send('setoption name Threads value 1');
    e._send('setoption name Hash value 16');
    e._send('setoption name UCI_LimitStrength value false');
    await e._awaitReady();
    return e;
  }

  void _onLine(String l) {
    if (l == 'readyok') {
      _ready?.complete();
      _ready = null;
      return;
    }
    if (l.startsWith('info') && l.contains(' score ')) {
      _lastInfo = l;
      return;
    }
    if (l.startsWith('bestmove')) {
      final parts = l.split(' ');
      final b = parts.length > 1 ? parts[1] : '';
      _best?.complete(b);
      _best = null;
    }
  }

  void _send(String cmd) {
    try {
      _p.stdin.writeln(cmd);
    } catch (_) {}
  }

  Future<void> _awaitReady() async {
    final c = Completer<void>();
    _ready = c;
    _send('isready');
    await c.future.timeout(const Duration(seconds: 20));
  }

  Future<EngineEval> analyse(List<String> uciMoves, {int movetimeMs = 300}) async {
    _lastInfo = null;
    final pos = uciMoves.isEmpty ? 'position startpos' : 'position startpos moves ${uciMoves.join(' ')}';
    _send(pos);
    final c = Completer<String>();
    _best = c;
    _send('go movetime $movetimeMs');
    final best = await c.future.timeout(Duration(milliseconds: movetimeMs + 15000));
    final info = _lastInfo ?? '';
    final dm = RegExp(r'\bdepth (\d+)').firstMatch(info);
    final depth = dm == null ? null : int.tryParse(dm.group(1)!);
    int? cp, mate;
    final m = RegExp(r'score (cp|mate) (-?\d+)').firstMatch(info);
    if (m != null) {
      final v = int.tryParse(m.group(2)!);
      if (m.group(1) == 'cp') {
        cp = v;
      } else {
        mate = v;
      }
    }
    return EngineEval(cp: cp, mate: mate, depth: depth, best: best);
  }

  Future<void> quit() async {
    _send('quit');
    try {
      await _p.exitCode.timeout(const Duration(seconds: 3));
    } catch (_) {
      _p.kill();
    }
    _instance = null;
  }
}
