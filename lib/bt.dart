import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_classic_bluetooth/flutter_classic_bluetooth.dart';

/// Room name prefix: a phone that is hosting shows this as its bluetooth name,
/// so only app rooms appear in the list (paired devices never do).
const String kRoomPrefix = 'شلة · ';
const String kAppUuid = '8f1c2a44-6f3e-4a8b-9c2d-1e5a7b3c9d10';
const MethodChannel _bridge = MethodChannel('shalla/bt');

class Room {
  final String address;
  final String name;
  Room(this.address, this.name);
}

/// One RFCOMM link, in whichever direction it was made.
class Link {
  final BtcConnection conn;
  final bool host;
  final String peer;
  Link(this.conn, this.host, this.peer);
  Stream<Uint8List> get input => conn.input;
  void send(Map<String, dynamic> m) => conn.output.add(Uint8List.fromList(utf8.encode('${jsonEncode(m)}\n')));
}

class BtService {
  final FlutterClassicBluetooth _bt = FlutterClassicBluetooth();
  BtcServerSocket? _server;
  final List<Room> rooms = [];
  final List<String> log = [];
  bool scanning = false, hosting = false, discoverable = false;
  String? _oldName;

  void Function(Link link)? onLink;
  void Function(String why)? onDrop;
  void Function()? onChange;

  void _say(String s) {
    log.insert(0, s);
    if (log.length > 60) log.removeLast();
    onChange?.call();
  }

  Future<bool> ensurePermissions() async {
    final held = await _bt.checkPermissions(
        permissions: {BtcPermission.scan, BtcPermission.connect, BtcPermission.advertise});
    if (held == BtcPermissionStatus.granted || held == BtcPermissionStatus.notRequired) return true;
    final got = await _bt.requestPermissions(
        permissions: {BtcPermission.scan, BtcPermission.connect, BtcPermission.advertise});
    return got == BtcPermissionStatus.granted || got == BtcPermissionStatus.notRequired;
  }

  /// host: server first (registers the service record), then rename + discoverable
  Future<bool> host(String myName) async {
    if (!await ensurePermissions()) return false;
    try {
      await _bt.stopDiscovery();
      _server ??= await _bt.startServer(serviceName: 'ShallaGames', uuid: kAppUuid, secure: false);
      _server!.connections.listen((c) {
        _say('حد دخل: ${c.address}');
        onLink?.call(Link(c, true, c.address));
        c.input.listen((_) {}, onError: (_) {});
      });
      try {
        _oldName ??= await _bridge.invokeMethod<String>('getName');
        await _bridge.invokeMethod<bool>('setName', {'name': '$kRoomPrefix$myName'});
      } catch (_) {}
      discoverable = await _bt.setDiscoverable(300);
      hosting = true;
      _say(discoverable ? 'الأوضة ظاهرة باسم «$kRoomPrefix$myName»' : 'مقدرتش أخلّي الجهاز ظاهر');
      onChange?.call();
      return true;
    } catch (e) {
      _say('فشل الاستضافة: $e');
      return false;
    }
  }

  Future<void> stopHosting() async {
    hosting = false;
    try {
      await _server?.close();
    } catch (_) {}
    _server = null;
    if (_oldName != null) {
      try {
        await _bridge.invokeMethod<bool>('setName', {'name': _oldName});
      } catch (_) {}
      _oldName = null;
    }
    onChange?.call();
  }

  Future<void> scan() async {
    if (!await ensurePermissions()) return;
    rooms.clear();
    scanning = true;
    onChange?.call();
    try {
      await _bt.discoveryResults.listen((d) {
        final name = d.name ?? '';
        if (name.startsWith(kRoomPrefix) && !rooms.any((r) => r.address == d.address)) {
          rooms.add(Room(d.address, name.substring(kRoomPrefix.length)));
          onChange?.call();
        }
      }).asFuture<void>().timeout(const Duration(seconds: 12), onTimeout: () {});
    } catch (_) {}
    try {
      await _bt.startDiscovery();
    } catch (e) {
      _say('الاكتشاف فشل: $e');
    }
    scanning = false;
    onChange?.call();
  }

  Future<Link?> join(Room r) async {
    if (!await ensurePermissions()) return null;
    for (final secure in [false, true]) {
      try {
        final c = await _bt.connect(address: r.address, uuid: kAppUuid, secure: secure,
            timeout: const Duration(seconds: 20));
        _say('دخلت أوضة ${r.name}');
        final link = Link(c, false, r.name);
        onLink?.call(link);
        return link;
      } catch (e) {
        _say('محاولة ${secure ? 'secure' : 'insecure'} فشلت');
      }
    }
    onDrop?.call('مقدرتش أدخل الأوضة');
    return null;
  }

  /// newline-delimited json, one line per message
  Stream<Map<String, dynamic>> lines(Link l) =>
      l.input.map((b) => utf8.decode(b)).transform(const LineSplitter()).map((s) {
        try {
          return jsonDecode(s) as Map<String, dynamic>;
        } catch (_) {
          return <String, dynamic>{};
        }
      }).where((m) => m.isNotEmpty);
}
