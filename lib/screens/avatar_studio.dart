import 'package:flutter/material.dart';
import '../data/signs.dart';
import '../state.dart';
import '../widgets/avatar.dart';
import '../widgets/common.dart';
import '../link/protocol.dart';

class AvatarStudioScreen extends StatefulWidget {
  const AvatarStudioScreen({super.key});
  @override
  State<AvatarStudioScreen> createState() => _State();
}

class _State extends State<AvatarStudioScreen> {
  final _ctrl = AvatarController();
  final _name = TextEditingController();
  int _test = 0;
  bool _playing = false;
  String _caption = '';

  static const _skin = [0xFFF3D2B3, 0xFFE0AC82, 0xFFC58C62, 0xFFA06A45, 0xFF6E4630];
  static const _hair = [0xFF2B2320, 0xFF5A3A22, 0xFFB07B3C, 0xFF7C7C80, 0xFF16202E];
  static const _outfit = [0xFF2C68CC, 0xFF17935F, 0xFFC0502A, 0xFF7C4DC9, 0xFF2B3445];
  static const _bg = [0xFFDCE8F6, 0xFFE4F1E6, 0xFFF6E6DA, 0xFFE9E3F4, 0xFF1A2538];

  @override
  void dispose() {
    _ctrl.dispose();
    _name.dispose();
    super.dispose();
  }

  Widget _swatches(List<int> colors, int current, void Function(int) set) => Wrap(spacing: 10, runSpacing: 8, children: [
        for (final c in colors)
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => app.update(() => set(c)),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == current ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant, width: c == current ? 3 : 1)),
            ),
          ),
      ]);

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)));

  void _try() {
    if (_playing) {
      _ctrl.stop();
      setState(() => _playing = false);
      return;
    }
    final s = kSigns[_test];
    setState(() => _playing = true);
    _ctrl.play(framesOf([Unit(s.ar, true, s.seq)]), speed: app.avatar.speed, onStep: (u) {
      if (mounted) setState(() => _caption = (u >= 0 && app.settings.subtitles) ? s.ar : '');
    }, onEnd: () {
      if (mounted) setState(() => _playing = false);
    });
  }

  Widget _preview() {
    final a = app.avatar;
    final view = a.hudFrame
        ? Container(
            decoration: BoxDecoration(color: const Color(0xFF02060D), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF1B2A42), width: 6)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(alignment: Alignment.center, children: [
                FractionallySizedBox(heightFactor: (a.size / 100).clamp(.3, 1.0), child: AvatarView(_ctrl, a, radius: 0)),
                Positioned(
                    bottom: 6,
                    child: Text(_caption, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 4)]))),
              ]),
            ),
          )
        : Column(children: [
            Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 300 * (a.size / 100)), child: AvatarView(_ctrl, a))),
            const SizedBox(height: 6),
            Text(_caption, style: Theme.of(context).textTheme.titleMedium),
          ]);
    return view;
  }

  @override
  Widget build(BuildContext context) {
    final a = app.avatar;
    final cs = Theme.of(context).colorScheme;
    return AppPage('استوديو الأفاتار', 'خصّص شكل الأفاتار الذي يظهر على النظارة وجرّبه قبل الإرسال.', [
      TwoCol([
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: false, label: Text('معاينة عادية')), ButtonSegment(value: true, label: Text('معاينة النظارة'))],
            selected: {a.hudFrame},
            onSelectionChanged: (s) => app.update(() => a.hudFrame = s.first),
          ),
          const SizedBox(height: 12),
          _preview(),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: DropdownButtonFormField<int>(
              value: _test,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, labelText: 'إشارة للتجربة'),
              items: [for (var i = 0; i < kSigns.length; i++) DropdownMenuItem(value: i, child: Text(kSigns[i].ar))],
              onChanged: (v) => setState(() => _test = v ?? 0),
            )),
            const SizedBox(width: 10),
            FilledButton.icon(onPressed: _try, icon: Icon(_playing ? Icons.pause : Icons.play_arrow), label: Text(_playing ? 'إيقاف' : 'تجربة')),
          ]),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('الإعدادات المحفوظة'),
          Row(children: [
            Expanded(child: TextField(controller: _name, decoration: const InputDecoration(hintText: 'اسم الإعداد', border: OutlineInputBorder(), isDense: true))),
            const SizedBox(width: 8),
            OutlinedButton(
                onPressed: () {
                  final n = _name.text.trim();
                  if (n.isEmpty) return toast(context, 'اكتب اسماً للإعداد');
                  app.update(() => app.presets.add(AvatarPreset(n, a.copy())));
                  _name.clear();
                  toast(context, 'تم حفظ الإعداد');
                },
                child: const Text('حفظ الحالي')),
          ]),
          for (var i = 0; i < app.presets.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(radius: 14, backgroundColor: Color(app.presets[i].cfg.outfit), child: CircleAvatar(radius: 6, backgroundColor: Color(app.presets[i].cfg.skin))),
              title: Text(app.presets[i].name, style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                TextButton(
                    onPressed: () {
                      final c = app.presets[i].cfg.copy();
                      app.update(() => a.load(c.toJson()));
                      toast(context, 'تم تطبيق الإعداد');
                    },
                    child: const Text('تطبيق')),
                if (app.presets.length > 1) IconButton(onPressed: () => app.update(() => app.presets.removeAt(i)), icon: const Icon(Icons.delete_outline)),
              ]),
            ),
        ])),
      ], [
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('المظهر'),
          _label('لون البشرة'),
          _swatches(_skin, a.skin, (c) => a.skin = c),
          _label('الشعر'),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'short', label: Text('قصير')),
              ButtonSegment(value: 'long', label: Text('طويل')),
              ButtonSegment(value: 'hijab', label: Text('حجاب')),
              ButtonSegment(value: 'none', label: Text('بدون')),
            ],
            selected: {a.style},
            onSelectionChanged: (s) => app.update(() => a.style = s.first),
          ),
          const SizedBox(height: 8),
          _swatches(_hair, a.hair, (c) => a.hair = c),
          _label('لون الملابس'),
          _swatches(_outfit, a.outfit, (c) => a.outfit = c),
          _label('الخلفية'),
          _swatches(_bg, a.bg, (c) => a.bg = c),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('العرض على النظارة'),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 'full', label: Text('كامل الجسم')), ButtonSegment(value: 'upper', label: Text('النصف العلوي'))],
            selected: {a.view},
            onSelectionChanged: (s) => app.update(() => a.view = s.first),
          ),
          SliderRow('حجم الأفاتار', a.size, 50, 120, '${a.size.round()}%', (v) => app.update(() => a.size = v), divisions: 14, subtitle: 'يتحكم في حجمه داخل شاشة النظارة'),
          SliderRow('سرعة الإشارة', a.speed, .5, 1.5, '${a.speed}×', (v) => app.update(() => a.speed = double.parse(v.toStringAsFixed(2))), divisions: 4),
          SwitchRow('إبراز اليدين', a.glow, (v) => app.update(() => a.glow = v), subtitle: 'حلقة ملونة حول اليدين لتسهيل المتابعة'),
          SwitchRow('ترجمة نصية أسفل الأفاتار', app.settings.subtitles, (v) => app.update(() => app.settings.subtitles = v)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () {
                  app.update(() => a.reset());
                  toast(context, 'تمت الاستعادة');
                },
                child: const Text('استعادة الافتراضي')),
            FilledButton.icon(
                onPressed: () {
                  toast(context, app.sendToGlasses(Msg.avatar(a.toJson())));
                  app.pushGlassesSettings();
                },
                icon: const Icon(Icons.send, size: 18),
                label: const Text('إرسال إلى النظارة')),
          ]),
          const SizedBox(height: 4),
          Text('الإعدادات تُحفظ تلقائياً.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        ])),
      ]),
    ]);
  }
}
