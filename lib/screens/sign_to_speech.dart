import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/signs.dart';
import '../state.dart';
import '../web/embed.dart';
import '../widgets/common.dart';

class _Fb {
  final String kind; // idle | ok | low | none
  final Sign? sign;
  final double conf;
  final int ms;
  const _Fb(this.kind, [this.sign, this.conf = 0, this.ms = 0]);
}

class SignToSpeechScreen extends StatefulWidget {
  const SignToSpeechScreen({super.key});
  @override
  State<SignToSpeechScreen> createState() => _State();
}

class _State extends State<SignToSpeechScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  final _rnd = math.Random();
  final _words = <String>[];
  final _confs = <double>[];
  _Fb _fb = const _Fb('idle');
  bool _capturing = false, _handOn = true;
  int _lastMs = 280;
  String _cat = 'الكل', _q = '';
  Timer? _timer;

  @override
  void dispose() {
    _devSub?.cancel();
    _labSub?.cancel();
    _timer?.cancel();
    _anim.dispose();
    app.stopSpeak();
    super.dispose();
  }

  StreamSubscription<Map<String, dynamic>>? _devSub, _labSub;
  bool _real = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      // Signs recognised by Sign Lab (embedded camera).
      _labSub = signLabMessages().listen((m) {
        final i = signIndexFrom(m);
        if (i == null || !mounted) return;
        _recognize(i, (m['conf'] is num) ? (m['conf'] as num).toDouble() : 1.0, ms: (m['ms'] is num) ? (m['ms'] as num).toInt() : null);
      });
    }
    // Signs coming from the real brooch.
    _devSub = app.incomingSign.stream.listen((m) {
      final i = signIndexFrom(m);
      if (i == null || !mounted) return;
      _recognize(i, (m['conf'] is num) ? (m['conf'] as num).toDouble() : 1.0, ms: (m['ms'] is num) ? (m['ms'] as num).toInt() : null);
    });
  }

  void _recognize(int i, double conf, {int? ms}) {
    if (!app.running) {
      toast(context, 'شغّل النظام أولاً');
      return;
    }
    final s = kSigns[i];
    ms ??= 220 + _rnd.nextInt(160);
    if (conf < app.settings.threshold) {
      setState(() => _fb = _Fb('low', s, conf, ms!));
      return;
    }
    setState(() {
      _fb = _Fb('ok', s, conf, ms!);
      _words.add(signText(s, app.settings.outLang));
      _confs.add(conf);
      _lastMs = ms!;
    });
    if (app.settings.haptics) HapticFeedback.lightImpact();
    if (app.settings.autoSpeak) app.speak(_words.last);
  }

  void _tick() {
    if (!_capturing || !app.running || !mounted) return;
    if (_rnd.nextDouble() < .14) {
      setState(() {
        _handOn = false;
        _fb = const _Fb('none');
      });
      Future.delayed(const Duration(milliseconds: 900), () => mounted ? setState(() => _handOn = true) : null);
      return;
    }
    _recognize(_rnd.nextInt(kSigns.length), .5 + _rnd.nextDouble() * .5);
  }

  void _toggleCapture() {
    if (!app.running) {
      toast(context, 'شغّل النظام أولاً');
      return;
    }
    setState(() => _capturing = !_capturing);
    _timer?.cancel();
    if (_capturing) _timer = Timer.periodic(const Duration(milliseconds: 2400), (_) => _tick());
  }

  Future<void> _say() async {
    if (_words.isEmpty) return toast(context, 'لا توجد جملة للنطق');
    final text = _words.join(' ');
    final err = await app.speak(text);
    final avg = _confs.isEmpty ? .85 : _confs.reduce((a, b) => a + b) / _confs.length;
    app.addHistory('s2t', text, avg, _lastMs);
    if (mounted) toast(context, err ?? (app.settings.saveHistory ? 'تم النطق والحفظ في السجل' : 'تم النطق'));
  }

  Widget _feedback(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    switch (_fb.kind) {
      case 'idle':
        return Text('ابدأ الالتقاط أو اضغط على إشارة لتجربة التعرف.', style: TextStyle(color: cs.onSurfaceVariant));
      case 'none':
        return const Row(children: [
          Icon(Icons.pan_tool_alt_outlined, color: Colors.orange),
          SizedBox(width: 10),
          Expanded(child: Text('لا توجد يد في الإطار. قرّب يدك من البروش.', style: TextStyle(fontWeight: FontWeight.w700))),
        ]);
      default:
        final ok = _fb.kind == 'ok';
        final col = ok ? Colors.green : Colors.orange;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ok ? 'تم التعرف' : 'ثقة منخفضة، أعد الإشارة', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          Text(signText(_fb.sign!, app.settings.outLang), style: Theme.of(c).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: LinearProgressIndicator(value: _fb.conf, color: col, minHeight: 8, borderRadius: BorderRadius.circular(8))),
            const SizedBox(width: 10),
            Text('${(_fb.conf * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Text('${_fb.ms}ms', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ]),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = app.settings;
    final cats = ['الكل', ...{for (final s in kSigns) s.cat}];
    final qn = normAr(_q);
    final shown = [
      for (var i = 0; i < kSigns.length; i++)
        if ((_cat == 'الكل' || kSigns[i].cat == _cat) && (qn.isEmpty || normAr(kSigns[i].ar).contains(qn))) i
    ];

    return AppPage('ترجمة الإشارة إلى صوت', 'البروش يلتقط الإشارات ويحوّلها إلى كلام عربي.', [
      if (!app.running) StoppedBanner(() => toast(context, app.toggleSystem())),
      if (kIsWeb)
        AppCard(
            child: SwitchRow('استخدام الكاميرا الحقيقية (Sign Lab)', _real, (v) => setState(() => _real = v),
                subtitle: 'سجّل إشاراتك مرة واحدة، وبعدها أي إشارة بيتعرف عليها بتدخل الجملة وتتنطق وتتسجل هنا.'))
      else
        AppCard(
            child: Row(children: [
          const Icon(Icons.videocam_outlined),
          const SizedBox(width: 10),
          const Expanded(child: Text('عايز تجرب بكاميرا حقيقية؟ افتح Sign Lab في المتصفح.')),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: () => launchUrl(Uri.parse('https://aliahmed650.github.io/echo-vision-control/signlab/'), mode: LaunchMode.externalApplication),
            child: const Text('فتح Sign Lab'),
          ),
        ])),
      TwoCol([
        _real
            ? SizedBox(height: 700, child: signLabView())
            : ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: Stack(fit: StackFit.expand, children: [
              AnimatedBuilder(
                animation: _anim,
                builder: (_, __) => CustomPaint(painter: _CamPainter(_anim.value * 8, _capturing, _handOn, st.showLandmarks)),
              ),
              PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(99)),
                    child: Text(_capturing ? '● التقاط مباشر' : 'متوقف', style: TextStyle(color: _capturing ? Colors.redAccent : Colors.white70, fontSize: 12)),
                  )),
              const PositionedDirectional(bottom: 8, start: 10, child: Text('بث تجريبي. الكاميرا الحقيقية على البروش.', style: TextStyle(color: Colors.white54, fontSize: 11))),
            ]),
          ),
        ),
        AppCard(
            child: Column(children: [
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: _toggleCapture, icon: Icon(_capturing ? Icons.pause : Icons.play_arrow), label: Text(_capturing ? 'إيقاف الالتقاط' : 'بدء الالتقاط'))),
          ]),
          const SizedBox(height: 8),
          SliderRow('الحد الأدنى للثقة', st.threshold, .4, .95, '${(st.threshold * 100).round()}%', (v) => app.update(() => st.threshold = v), divisions: 11, subtitle: 'الإشارات الأقل ثقة تُتجاهل'),
          SwitchRow('نطق كل كلمة فور التعرف', st.autoSpeak, (v) => app.update(() => st.autoSpeak = v)),
          SwitchRow('إظهار نقاط اليد', st.showLandmarks, (v) => app.update(() => st.showLandmarks = v)),
        ])),
      ], [
        AppCard(color: _fb.kind == 'ok' ? Colors.green.withValues(alpha: .12) : (_fb.kind == 'idle' ? null : Colors.orange.withValues(alpha: .14)), child: SizedBox(width: double.infinity, child: _feedback(context))),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Expanded(child: H2('الجملة الحالية')), if (_words.isNotEmpty) Text('${_words.length} كلمة', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))]),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(12)),
            child: _words.isEmpty
                ? Text('ستظهر الكلمات هنا.', style: TextStyle(color: cs.onSurfaceVariant))
                : Wrap(spacing: 8, runSpacing: 8, children: [
                    for (var i = 0; i < _words.length; i++)
                      InputChip(label: Text(_words[i], style: const TextStyle(fontSize: 16)), onDeleted: () => setState(() => _words.removeAt(i))),
                  ]),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton.icon(onPressed: _say, icon: const Icon(Icons.volume_up), label: const Text('نطق الجملة')),
            OutlinedButton.icon(onPressed: _words.isEmpty ? null : () => setState(() => _words.removeLast()), icon: const Icon(Icons.undo), label: const Text('تراجع')),
            OutlinedButton.icon(
                onPressed: _words.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: _words.join(' ')));
                        toast(context, 'تم النسخ');
                      },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('نسخ')),
            TextButton(onPressed: () => setState(() {
                  _words.clear();
                  _confs.clear();
                }), child: const Text('مسح')),
            ValueListenableBuilder<bool>(
                valueListenable: app.speaking,
                builder: (_, on, __) => on ? Icon(Icons.graphic_eq, color: cs.primary) : const SizedBox.shrink()),
          ]),
        ])),
      ]),
      AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H2('الإشارات المعرّفة (${kSigns.length})'),
        Text('اضغط على إشارة لمحاكاة أن الكاميرا التقطتها.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const SizedBox(height: 10),
        TextField(decoration: const InputDecoration(hintText: 'ابحث عن إشارة', prefixIcon: Icon(Icons.search), border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => _q = v)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [for (final c in cats) ChoiceChip(label: Text(c), selected: c == _cat, onSelected: (_) => setState(() => _cat = c))]),
        const SizedBox(height: 10),
        shown.isEmpty
            ? const Text('لا توجد نتائج.')
            : Wrap(spacing: 8, runSpacing: 8, children: [
                for (final i in shown) ActionChip(label: Text(signText(kSigns[i], st.outLang)), onPressed: () => _recognize(i, .72 + _rnd.nextDouble() * .27)),
              ]),
      ])),
    ]);
  }
}

class _CamPainter extends CustomPainter {
  final double t;
  final bool capturing, handOn, landmarks;
  _CamPainter(this.t, this.capturing, this.handOn, this.landmarks);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0A1322));
    final grid = Paint()
      ..color = const Color(0x1A78A0DC)
      ..strokeWidth = 1;
    for (double x = 0; x < s.width; x += 40) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), grid);
    }
    for (double y = 0; y < s.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), grid);
    }
    if (!capturing) {
      final tp = TextPainter(
        text: const TextSpan(text: 'الكاميرا متوقفة', style: TextStyle(color: Color(0x8CCFE0FA), fontSize: 18)),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset((s.width - tp.width) / 2, (s.height - tp.height) / 2));
      return;
    }
    final sy = (t * 140 / 8 * 8) % s.height;
    canvas.drawRect(
        Rect.fromLTWH(0, sy - 30, s.width, 30),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x005C9CFF), Color(0x405C9CFF)]).createShader(Rect.fromLTWH(0, sy - 30, s.width, 30)));
    if (!handOn) return;
    final cx = s.width * (.5 + math.sin(t * 1.3) * .03), cy = s.height * (.55 + math.cos(t * 1.7) * .025), sc = s.height * .17;
    if (landmarks) {
      final line = Paint()
        ..color = const Color(0xFF5C9CFF)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      final dot = Paint()..color = const Color(0xFFCFE0FA);
      const fingers = [(-.9, .55), (-.45, .9), (0.0, 1.0), (.45, .9), (.9, .5)];
      for (var i = 0; i < fingers.length; i++) {
        final f = fingers[i];
        final w = math.sin(t * 3 + i) * .12;
        var px = cx + f.$1 * sc * .55, py = cy;
        final path = Path()
          ..moveTo(cx, cy + sc * .25)
          ..lineTo(px, py);
        for (var j = 1; j <= 3; j++) {
          px += (f.$1 * .25 + w) * sc * .5;
          py -= f.$2 * sc * .42;
          path.lineTo(px, py);
        }
        canvas.drawPath(path, line);
        canvas.drawCircle(Offset(px, py), 4, dot);
      }
      canvas.drawCircle(Offset(cx, cy + sc * .25), 6, dot);
    }
    final box = Paint()
      ..color = const Color(0xE63CCB8E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(Rect.fromLTWH(cx - sc * 1.1, cy - sc * 1.9, sc * 2.2, sc * 2.7), box);
  }

  @override
  bool shouldRepaint(covariant _CamPainter old) => true;
}
