import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/signs.dart';
import '../state.dart';
import '../widgets/avatar.dart';
import '../widgets/common.dart';
import '../link/protocol.dart';

class SpeechToSignScreen extends StatefulWidget {
  const SpeechToSignScreen({super.key});
  @override
  State<SpeechToSignScreen> createState() => _State();
}

class _State extends State<SpeechToSignScreen> {
  final _ctrl = AvatarController();
  final _tx = TextEditingController();
  List<Unit> _units = [];
  int _cur = -1;
  bool _playing = false, _listening = false;
  String _caption = '—';

  static const _samples = ['مرحبا ازيك', 'أنا عايز ماء', 'أين الحمام', 'محتاج مساعدة دكتور', 'صباح الخير شكرا', 'أنا تعبان محمد'];
  static const _quick = ['مرحبا ازيك', 'شكرا من فضلك', 'أين الحمام', 'أحتاج مساعدة', 'أنا اسمي علي', 'أريد أكل', 'مع السلامة'];

  StreamSubscription<Map<String, dynamic>>? _devSub;

  @override
  void initState() {
    super.initState();
    // Speech recognised by the real brooch: show it (history + glasses are handled in AppState).
    _devSub = app.incomingSpeech.stream.listen((m) {
      if (!mounted) return;
      _tx.text = (m['text'] ?? '').toString();
      _run(save: false, send: false);
    });
    final p = app.pendingT2S;
    if (p != null) {
      app.pendingT2S = null;
      _tx.text = p;
      if (app.running) WidgetsBinding.instance.addPostFrameCallback((_) => _run(save: false));
    }
  }

  @override
  void dispose() {
    _devSub?.cancel();
    _ctrl.dispose();
    _tx.dispose();
    super.dispose();
  }

  void _start() {
    if (_units.isEmpty) return toast(context, 'لا يوجد ما يُعرض');
    setState(() => _playing = true);
    _ctrl.play(framesOf(_units), speed: app.avatar.speed, loop: app.settings.loopPlayback, onStep: (u) {
      if (!mounted) return;
      setState(() {
        _cur = u;
        _caption = (u >= 0 && app.settings.subtitles) ? _units[u].text : '—';
      });
    }, onEnd: () {
      if (mounted) setState(() => _playing = false);
    });
  }

  void _run({bool save = true, bool send = true}) {
    final t = _tx.text.trim();
    if (t.isEmpty) return toast(context, 'اكتب جملة أولاً');
    if (!app.running) return toast(context, 'شغّل النظام أولاً');
    setState(() {
      _units = translateText(t);
      _cur = -1;
    });
    if (save) app.addHistory('t2s', t, 0, 0);
    if (send) app.sendToGlasses(Msg.show(_units, app.avatar.speed, app.settings.loopPlayback));
    _start();
  }

  Future<void> _mic() async {
    if (_listening) return;
    if (app.mutedMic) return toast(context, 'ميكروفون البروش مكتوم');
    setState(() => _listening = true);
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    final s = _samples[math.Random().nextInt(_samples.length)];
    _tx.text = s;
    setState(() => _listening = false);
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final matched = _units.where((u) => u.matched).length;
    return AppPage('ترجمة الصوت إلى إشارة', 'ما يقوله المتحدث يتحول إلى أفاتار يشير على النظارة.', [
      if (!app.running) StoppedBanner(() => toast(context, app.toggleSystem())),
      TwoCol([
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _tx,
            minLines: 3,
            maxLines: 5,
            style: const TextStyle(fontSize: 17),
            decoration: const InputDecoration(labelText: 'النص المسموع', hintText: 'اكتب جملة أو اضغط محاكاة الميكروفون', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: _run, child: const Text('ترجمة إلى إشارة')),
            OutlinedButton.icon(onPressed: _mic, icon: const Icon(Icons.mic), label: const Text('محاكاة الميكروفون')),
            TextButton(
                onPressed: () {
                  _ctrl.stop();
                  _tx.clear();
                  setState(() {
                    _units = [];
                    _playing = false;
                    _caption = '—';
                  });
                },
                child: const Text('مسح')),
          ]),
          if (_listening)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('جاري الاستماع إلى البروش...', style: TextStyle(color: cs.onSurfaceVariant))),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('عبارات سريعة'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in _quick)
              ActionChip(
                  label: Text(t),
                  onPressed: () {
                    _tx.text = t;
                    _run();
                  }),
          ]),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: H2('تسلسل الإشارات')),
            if (_units.isNotEmpty) Text('$matched من ${_units.length} لها إشارة', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ]),
          if (_units.isEmpty)
            Text('اكتب جملة أولاً.', style: TextStyle(color: cs.onSurfaceVariant))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < _units.length; i++)
                Chip(
                  label: Text(_units[i].text, style: TextStyle(color: i == _cur ? cs.onPrimary : (_units[i].matched ? null : Colors.orange))),
                  backgroundColor: i == _cur ? cs.primary : null,
                  side: _units[i].matched ? null : const BorderSide(color: Colors.orange),
                ),
            ]),
          const SizedBox(height: 8),
          Text('الكلمات ذات الإطار البرتقالي ليس لها إشارة محفوظة، فتُعرض بالتهجئة.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        ])),
      ], [
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: AvatarView(_ctrl, app.avatar))),
          const SizedBox(height: 8),
          Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
              child: Text(_caption, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton.icon(
                onPressed: () {
                  if (_playing) {
                    _ctrl.stop();
                    setState(() {
                      _playing = false;
                      _cur = -1;
                    });
                  } else if (_units.isEmpty) {
                    _run();
                  } else {
                    _start();
                  }
                },
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(_playing ? 'إيقاف' : 'تشغيل')),
            SegmentedButton<double>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: .5, label: Text('0.5×')),
                ButtonSegment(value: 1, label: Text('1×')),
                ButtonSegment(value: 1.5, label: Text('1.5×')),
              ],
              selected: {app.avatar.speed},
              onSelectionChanged: (s) => app.update(() => app.avatar.speed = s.first),
            ),
          ]),
          SwitchRow('تكرار العرض', app.settings.loopPlayback, (v) => app.update(() => app.settings.loopPlayback = v)),
          OutlinedButton.icon(
              onPressed: () {
                if (_units.isEmpty) return toast(context, 'ترجم جملة أولاً');
                toast(context, app.sendToGlasses(Msg.show(_units, app.avatar.speed, app.settings.loopPlayback)));
              },
              icon: const Icon(Icons.send, size: 18),
              label: const Text('إرسال إلى النظارة')),
        ])),
      ]),
    ]);
  }
}
