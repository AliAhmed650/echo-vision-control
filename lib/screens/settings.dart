import 'package:flutter/material.dart';
import '../auth/auth_service.dart';
import '../state.dart';
import '../widgets/common.dart';
import '../widgets/connect_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _State();
}

class _State extends State<SettingsScreen> {
  bool _confirmWipe = false;

  Widget _dd<T>(String title, T value, Map<T, String> items, ValueChanged<T> on, {String? sub}) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: sub == null ? null : Text(sub),
        trailing: DropdownButton<T>(
            value: value,
            underline: const SizedBox.shrink(),
            items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => v == null ? null : on(v)),
      );

  Widget _device(BuildContext c, String name, bool isBrooch) {
    final d = isBrooch ? app.brooch : app.glasses;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(name),
      subtitle: Text(d.on ? '${d.linked ? d.linkLabel : 'محاكاة'} · بطارية ${d.battery.round()}% · إصدار ${d.fw}' : 'غير متصل'),
      trailing: OutlinedButton(onPressed: () => d.on ? toast(c, app.setDevice(isBrooch, false)) : showConnectSheet(c, isBrooch), child: Text(d.on ? 'فصل' : 'اقتران')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = app.settings;
    final cs = Theme.of(context).colorScheme;
    return AppPage('الإعدادات', 'تُحفظ تلقائياً في حسابك.', [
      AppCard(
          child: Row(children: [
        CircleAvatar(backgroundColor: cs.primaryContainer, child: Icon(Icons.person, color: cs.onPrimaryContainer)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('الحساب', style: TextStyle(fontWeight: FontWeight.w700)),
          Text(app.email ?? '', textDirection: TextDirection.ltr, style: TextStyle(color: cs.onSurfaceVariant)),
        ])),
        OutlinedButton.icon(onPressed: () => auth.signOut(), icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
      ])),
      TwoCol([
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('الصوت والنطق'),
          _dd<String>('لهجة الصوت', s.outLang, {'msa': 'فصحى', 'egy': 'مصري'}, (v) => app.update(() => s.outLang = v), sub: 'تؤثر على الكلمات المنطوقة والمكتوبة'),
          SliderRow('سرعة الكلام', s.rate, .5, 1.5, '${s.rate.toStringAsFixed(1)}×', (v) => app.update(() => s.rate = double.parse(v.toStringAsFixed(1))), divisions: 10),
          SliderRow('درجة الصوت', s.pitch, .5, 1.5, '${s.pitch.toStringAsFixed(1)}×', (v) => app.update(() => s.pitch = double.parse(v.toStringAsFixed(1))), divisions: 10),
          SliderRow('مستوى الصوت', s.volume, 0, 1, '${(s.volume * 100).round()}%', (v) => app.update(() => s.volume = double.parse(v.toStringAsFixed(1))), divisions: 10),
          SwitchRow('نطق تلقائي', s.autoSpeak, (v) => app.update(() => s.autoSpeak = v), subtitle: 'يتحدث البروش بعد كل إشارة مؤكدة'),
          FilledButton.tonalIcon(
              onPressed: () => app.speak(s.outLang == 'egy' ? 'ازيك. أنا بروش إيكو فيجن' : 'مرحبا. أنا بروش إيكو فيجن'),
              icon: const Icon(Icons.volume_up),
              label: const Text('تجربة الصوت')),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('التعرف على الإشارة'),
          SliderRow('الحد الأدنى للثقة', s.threshold, .4, .95, '${(s.threshold * 100).round()}%', (v) => app.update(() => s.threshold = v), divisions: 11, subtitle: 'الإشارات الأقل ثقة تُتجاهل'),
          SwitchRow('إظهار نقاط اليد في المعاينة', s.showLandmarks, (v) => app.update(() => s.showLandmarks = v)),
          SwitchRow('اهتزاز عند التعرف', s.haptics, (v) => app.update(() => s.haptics = v), subtitle: 'تأكيد لمسي على الهاتف'),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('الخصوصية'),
          SwitchRow('حفظ سجل الترجمة', s.saveHistory, (v) => app.update(() => s.saveHistory = v), subtitle: 'عند الإيقاف لن تُسجَّل ترجمات جديدة'),
          _dd<int>('مدة الاحتفاظ بالسجل', s.retention, {7: '7 أيام', 30: '30 يوماً', 90: '90 يوماً', 365: 'سنة'}, (v) {
            app.update(() => s.retention = v);
            app.pruneHistory();
          }, sub: 'المفضلة لا تُحذف'),
          if (!_confirmWipe)
            TextButton.icon(style: TextButton.styleFrom(foregroundColor: Colors.red), onPressed: () => setState(() => _confirmWipe = true), icon: const Icon(Icons.delete_outline), label: const Text('حذف كل بيانات السجل'))
          else
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('حذف السجل والمفضلة؟'),
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () {
                    app.update(() => app.history.clear());
                    setState(() => _confirmWipe = false);
                    toast(context, 'تم حذف بيانات السجل');
                  },
                  child: const Text('نعم')),
              TextButton(onPressed: () => setState(() => _confirmWipe = false), child: const Text('إلغاء')),
            ]),
        ])),
      ], [
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('الأجهزة'),
          _device(context, 'البروش الذكي', true),
          _device(context, 'النظارة الذكية', false),
          SliderRow('تنبيه البطارية المنخفضة', s.lowBatt.toDouble(), 10, 40, '${s.lowBatt}%', (v) => app.update(() => s.lowBatt = v.round()), divisions: 6),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('شاشة النظارة'),
          SliderRow('السطوع', s.glassesBright, 20, 100, '${s.glassesBright.round()}%', (v) {
            app.update(() => s.glassesBright = v);
            app.pushGlassesSettings();
          }, divisions: 16),
          SwitchRow('ترجمة نصية مع الأفاتار', s.subtitles, (v) {
            app.update(() => s.subtitles = v);
            app.pushGlassesSettings();
          }),
          OutlinedButton(onPressed: () => navIndex.value = 3, child: const Text('فتح استوديو الأفاتار')),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('المظهر'),
          _dd<String>('سمة التطبيق', s.theme, {'system': 'حسب الجهاز', 'light': 'فاتح', 'dark': 'داكن'}, (v) => app.update(() => s.theme = v)),
        ])),
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('حول التطبيق'),
          Text('Echo Vision Control 1.0.0\nالتعرف على الإشارات والأجهزة في هذه النسخة محاكاة لعرض تجربة الاستخدام، وجاهزة للربط بالأجهزة الحقيقية.', style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          OutlinedButton(
              onPressed: () {
                app.update(() => s.reset());
                toast(context, 'تمت استعادة الإعدادات');
              },
              child: const Text('استعادة الإعدادات الافتراضية')),
        ])),
      ]),
    ]);
  }
}
