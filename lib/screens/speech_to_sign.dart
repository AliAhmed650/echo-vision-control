import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../data/signs.dart';
import '../speech/web_stt.dart';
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
  final stt.SpeechToText _stt = stt.SpeechToText();
  bool _sttOk = false, _gotFinal = false;
  String? _locale;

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
    _stt.cancel();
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

  Future<void> _initStt() async {
    try {
      _sttOk = await _stt.initialize(
        onStatus: (st) {
          if ((st == 'done' || st == 'notListening') && mounted && _listening) {
            setState(() => _listening = false);
            if (!_gotFinal && _tx.text.trim().isNotEmpty) {
              _gotFinal = true;
              _run();
            }
          }
        },
        onError: (e) {
          if (!mounted) return;
          setState(() => _listening = false);
          toast(context, 'تعذر التعرف على الصوت (${e.errorMsg}). جرّب تاني.');
        },
      );
      if (_sttOk) {
        final ls = await _stt.locales();
        String? pick(bool Function(String) f) {
          for (final l in ls) {
            if (f(l.localeId)) return l.localeId;
          }
          return null;
        }
        _locale = pick((id) => id.replaceAll('-', '_').toLowerCase() == 'ar_eg') ?? pick((id) => id.toLowerCase().startsWith('ar'));
        if (_locale == null && kIsWeb) _locale = 'ar-EG';
      }
    } catch (_) {
      _sttOk = false;
    }
  }

  /// Real speech recognition (phone microphone, Arabic). Falls back to a simulated phrase if unavailable.
  String _webErr(String e) => switch (e) {
        'not-allowed' => 'الميكروفون مرفوض. اسمح به للموقع من إعدادات Safari.',
        'service-not-allowed' => 'خدمة الإملاء مقفولة. فعّلها: الإعدادات ← عام ← لوحة المفاتيح ← تفعيل الإملاء.',
        'no-speech' => 'ماسمعتش صوت. اضغط وتكلم على طول.',
        'audio-capture' => 'مفيش ميكروفون متاح.',
        'language-not-supported' => 'اللغة العربية مش مدعومة على الجهاز ده.',
        'aborted' => 'الاستماع اتقطع. جرّب تاني.',
        _ => 'خطأ في التعرف على الصوت: $e',
      };

  /// Web: must start the recognizer synchronously inside the tap (Safari requirement).
  void _micWeb({String lang = 'ar-EG'}) {
    if (_listening) {
      webStt.stop();
      return;
    }
    if (app.mutedMic) return toast(context, 'ميكروفون البروش مكتوم');
    if (!webStt.supported) {
      toast(context, 'المتصفح ده مش بيدعم التعرف على الكلام. استخدم Safari أو Chrome.');
      _simulateMic();
      return;
    }
    _gotFinal = false;
    setState(() => _listening = true);
    webStt.start(
      lang: lang,
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() => _tx.text = text);
        if (isFinal && !_gotFinal) {
          _gotFinal = true;
          _run();
        }
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _listening = false);
        if (e == 'language-not-supported' && lang == 'ar-EG') {
          toast(context, 'اللهجة المصرية مش مدعومة، اضغط تاني وهجرب العربية العامة.');
          _webLang = 'ar-SA';
          return;
        }
        toast(context, _webErr(e));
      },
      onEnd: () {
        if (!mounted) return;
        if (_listening) setState(() => _listening = false);
        if (!_gotFinal && _tx.text.trim().isNotEmpty) {
          _gotFinal = true;
          _run();
        }
      },
    );
  }

  String _webLang = 'ar-EG';

  Future<void> _mic() async {
    if (kIsWeb) {
      _micWeb(lang: _webLang);
      return;
    }
    if (_listening) {
      await _stt.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (app.mutedMic) return toast(context, 'ميكروفون البروش مكتوم');
    if (!_sttOk) await _initStt();
    if (!mounted) return;
    if (!_sttOk) {
      toast(context, 'التعرف على الكلام مش متاح على الجهاز ده، هستخدم جملة تجريبية.');
      await _simulateMic();
      return;
    }
    _gotFinal = false;
    setState(() => _listening = true);
    await _stt.listen(
      localeId: _locale,
      listenFor: const Duration(seconds: 25),
      pauseFor: const Duration(seconds: 3),
      listenOptions: stt.SpeechListenOptions(partialResults: true, cancelOnError: true),
      onResult: (r) {
        if (!mounted) return;
        setState(() => _tx.text = r.recognizedWords);
        if (r.finalResult && !_gotFinal) {
          _gotFinal = true;
          setState(() => _listening = false);
          _run();
        }
      },
    );
  }

  Future<void> _simulateMic() async {
    setState(() => _listening = true);
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    _tx.text = _samples[math.Random().nextInt(_samples.length)];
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
            decoration: const InputDecoration(labelText: 'النص المسموع', hintText: 'اكتب جملة أو اضغط تحدث الآن', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: _run, child: const Text('ترجمة إلى إشارة')),
            OutlinedButton.icon(onPressed: _mic, icon: Icon(_listening ? Icons.stop : Icons.mic), label: Text(_listening ? 'إيقاف الاستماع' : 'تحدث الآن')),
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
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('جاري الاستماع... تحدث الآن بالعربي', style: TextStyle(color: cs.onSurfaceVariant))),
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
