import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'main.dart' show kBg, kLime, kTx, kTx2, bigButton, cardDeco;
import 'net_download.dart';

/// One-time download of the Stockfish evaluation network. It is kept outside
/// the APK so every later update stays small.
class NetDownloadPage extends StatefulWidget {
  const NetDownloadPage({super.key, this.allowSkip = true});
  final bool allowSkip;
  @override
  State<NetDownloadPage> createState() => _NetDownloadPageState();
}

class _NetDownloadPageState extends State<NetDownloadPage> {
  final _dm = DownloadManager.instance;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _dm.addListener(_tick);
  }

  @override
  void dispose() {
    _dm.removeListener(_tick);
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  Future<void> _start() async {
    setState(() => _started = true);
    final f = await netFile();
    final ok = await _dm.download(Uri.parse(kNetUrl), f);
    if (!mounted) return;
    if (ok) {
      await const MethodChannelNotify().done();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _dm.state;
    final done = s.done;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('ملف التحليل'),
        actions: [
          if (!_started && widget.allowSkip)
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('بعدين', style: TextStyle(color: kTx2)),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: cardDeco(r: 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('مرة واحدة بس', style: TextStyle(color: kLime, fontSize: 12.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text(
                        'تحليل الماتشات محتاج ملف قوة الشطرنج (شبكة ستوك فيش). حجمه ١٣٢ ميجا، وبيتنزّل مرة واحدة بس وبيفضل على جهازك — كل تحديث للعبة بعد كده بيبقى صغير ومش بينزّله تاني.',
                        style: TextStyle(color: kTx, fontSize: 13.5, height: 1.7),
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        const Icon(Icons.sd_storage_outlined, size: 15, color: kTx2),
                        const SizedBox(width: 6),
                        Text('مساحة على الجهاز: ${fmtBytes(138360528)}',
                            style: const TextStyle(color: kTx2, fontSize: 12)),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: cardDeco(r: 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('اللي هتاخده بعد التنزيل', style: TextStyle(color: kTx, fontSize: 13.5, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      _benefit('تقييم كل نقلة في الماتش'),
                      _benefit('أحسن نقلة كانت متاحة في كل دور'),
                      _benefit('شارات للأخطاء والنقلات العبقرية'),
                      _benefit('شغّال من غير نت بعد كده'),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  if (_started || s.received > 0)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: cardDeco(r: 18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(
                            child: Text(done ? 'خلص التحميل' : 'بننزّل…',
                                style: const TextStyle(color: kTx, fontSize: 14, fontWeight: FontWeight.w800)),
                          ),
                          Text('${s.percent}%', style: const TextStyle(color: kLime, fontSize: 16, fontWeight: FontWeight.w900)),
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
                          done
                              ? 'الملف جاهز على الجهاز'
                              : '${fmtBytes(s.received)} من ${fmtBytes(s.total)}'
                                  '${s.bytesPerSecond > 0 ? ' · ${fmtBytes(s.bytesPerSecond.round())}/ث' : ''}',
                          style: const TextStyle(color: kTx2, fontSize: 12),
                        ),
                        if (s.error != null) ...[
                          const SizedBox(height: 8),
                          Text('حصلت مشكلة: ${s.error}', style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 12)),
                        ],
                      ]),
                    ),
                  if (!done)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'سيبه مفتوح لحد ما يخلص. لو قفلت الشاشة التحميل بيكمل في الخلفية.',
                        style: TextStyle(color: kTx2, fontSize: 11.5),
                      ),
                    ),
                ]),
              ),
            ),
            if (done)
              bigButton('تمام', onTap: () => Navigator.pop(context, true))
            else if (!_started)
              bigButton('نزّل ملف التحليل (${fmtBytes(138360528)})', onTap: _start)
            else if (s.error != null)
              bigButton('جرّب تاني', onTap: _start)
            else
              bigButton('بننزّل… ${s.percent}%', onTap: null),
          ]),
        ),
      ),
    );
  }
}

Widget _benefit(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: kLime.withValues(alpha: .18), borderRadius: BorderRadius.circular(6)),
          child: const Icon(Icons.check_rounded, size: 13, color: kLime),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: kTx2, fontSize: 12.5, height: 1.4))),
      ]),
    );

/// Fires the completion notification through the Android channel.
class MethodChannelNotify {
  const MethodChannelNotify();
  Future<void> done() async {
    try {
      await const MethodChannel('shalla/bt').invokeMethod('notify', {
        'title': 'الشلة جيمز',
        'body': 'ملف التحليل نزل خلاص، تقدر تحلّل ماتشاتك',
      });
    } catch (_) {}
  }
}
