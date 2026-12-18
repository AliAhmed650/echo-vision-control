import 'dart:async';
import 'package:flutter/material.dart';
import '../state.dart';
import '../widgets/common.dart';
import '../widgets/connect_sheet.dart';

class DashboardScreen extends StatefulWidget {
  DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String get uptime {
    if (app.since == null) return '—';
    final s = DateTime.now().difference(app.since!).inSeconds;
    return '${two(s ~/ 60)}:${two(s % 60)}';
  }

  Color battColor(double b) => b <= app.settings.lowBatt ? Colors.red : (b <= 40 ? Colors.orange : Colors.green);

  Widget device(BuildContext c, bool isBrooch) {
    final d = isBrooch ? app.brooch : app.glasses;
    final cs = Theme.of(c).colorScheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          CircleAvatar(backgroundColor: cs.primaryContainer, child: Icon(isBrooch ? Icons.sensors : Icons.visibility, color: cs.primary)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isBrooch ? 'البروش الذكي' : 'النظارة الذكية', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(isBrooch ? 'الكاميرا والميكروفون والسماعة' : 'عرض الأفاتار أمام المستخدم',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ])),
          Pill(d.on ? 'متصل' : 'غير متصل', d.on ? Colors.green : Colors.red),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.battery_5_bar, size: 18),
          const SizedBox(width: 6),
          const Text('البطارية'),
          const Spacer(),
          Text('${d.battery.round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: d.battery / 100, color: battColor(d.battery), minHeight: 8, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 10),
        Row(children: [
          const Text('قوة الاتصال'),
          const Spacer(),
          if (d.on)
            for (var i = 1; i <= 4; i++)
              Container(
                  margin: const EdgeInsets.only(left: 2),
                  width: 4,
                  height: 4.0 + i * 3,
                  color: i <= d.signal ? Colors.green : cs.outlineVariant)
          else
            const Text('—'),
        ]),
        const SizedBox(height: 4),
        Row(children: [const Text('إصدار البرنامج'), const Spacer(), Text(d.fw)]),
        Row(children: [const Text('مصدر البيانات'), const Spacer(), Text(d.linked ? d.linkLabel : 'محاكاة')]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton(onPressed: () => d.on ? toast(c, app.setDevice(isBrooch, false)) : showConnectSheet(c, isBrooch), child: Text(d.on ? 'فصل' : 'اتصال')),
          if (isBrooch) ...[
            OutlinedButton.icon(
                onPressed: () => app.setMute(spk: !app.mutedSpk),
                icon: const Icon(Icons.volume_up, size: 18),
                label: Text(app.mutedSpk ? 'تشغيل السماعة' : 'كتم السماعة')),
            OutlinedButton(
                onPressed: () => app.setMute(mic: !app.mutedMic),
                child: Text(app.mutedMic ? 'تشغيل الميكروفون' : 'كتم الميكروفون')),
          ] else ...[
            OutlinedButton.icon(
                onPressed: () => app.setGlassesDisplay(!d.display),
                icon: const Icon(Icons.visibility, size: 18),
                label: Text(d.display ? 'إطفاء الشاشة' : 'تشغيل الشاشة')),
            OutlinedButton(onPressed: () => toast(c, app.findGlasses()), child: const Text('البحث عن النظارة')),
          ],
        ]),
      ]),
    );
  }

  Widget stat(BuildContext c, String label, String value, String hint) => Expanded(
        child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          Text(value, style: Theme.of(c).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          Text(hint, style: TextStyle(fontSize: 11, color: Theme.of(c).colorScheme.onSurfaceVariant)),
        ])),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final today = app.history.where((h) => sameDay(h.ts, now)).toList();
    final s2t = app.history.where((h) => h.dir == 's2t' && h.conf > 0).toList();
    final avgConf = s2t.isEmpty ? 0 : (s2t.fold<double>(0, (a, h) => a + h.conf) / s2t.length * 100).round();
    final withMs = s2t.where((h) => h.ms > 0).toList();
    final avgMs = withMs.isEmpty ? 0 : (withMs.fold<int>(0, (a, h) => a + h.ms) / withMs.length).round();

    final days = List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      final list = app.history.where((h) => sameDay(h.ts, d));
      return (d, list.where((h) => h.dir == 's2t').length, list.where((h) => h.dir == 't2s').length);
    });
    var mx = 1;
    for (final d in days) {
      if (d.$2 > mx) mx = d.$2;
      if (d.$3 > mx) mx = d.$3;
    }
    const wd = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

    final alerts = <(IconData, String, Color)>[];
    if (!app.running) alerts.add((Icons.warning_amber_rounded, 'النظام متوقف حالياً.', Colors.orange));
    for (final (name, d) in [('البروش', app.brooch), ('النظارة', app.glasses)]) {
      if (!d.on) {
        alerts.add((Icons.link_off, '$name غير متصل.', Colors.red));
      } else if (d.battery <= app.settings.lowBatt) {
        alerts.add((Icons.battery_alert, 'بطارية $name منخفضة (${d.battery.round()}%). اشحنها قريباً.', Colors.red));
      }
    }
    if (alerts.isEmpty) alerts.add((Icons.check_circle, 'كل شيء يعمل بشكل طبيعي.', Colors.green));

    return AppPage('لوحة التحكم', 'حالة النظام والأجهزة في مكان واحد.', [
      AppCard(
          child: Row(children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('حالة النظام', style: TextStyle(color: cs.onSurfaceVariant)),
          Text(app.running ? 'يعمل' : 'متوقف', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
          Text('مدة التشغيل $uptime', style: TextStyle(color: cs.onSurfaceVariant)),
        ])),
        FilledButton.icon(
            onPressed: () => toast(context, app.toggleSystem()),
            icon: const Icon(Icons.power_settings_new),
            label: Text(app.running ? 'إيقاف النظام' : 'تشغيل النظام')),
      ])),
      TwoCol([device(context, true)], [device(context, false)]),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        stat(context, 'ترجمات اليوم', '${today.length}', '${today.where((h) => h.dir == 's2t').length} إشارة · ${today.where((h) => h.dir == 't2s').length} صوت'),
        const SizedBox(width: 10),
        stat(context, 'دقة التعرف', '$avgConf%', 'من ${s2t.length} إشارة'),
      ]),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        stat(context, 'زمن الاستجابة', '$avgMs ms', 'من الإشارة إلى الصوت'),
        const SizedBox(width: 10),
        stat(context, 'المفضلة', '${app.history.where((h) => h.fav).length}', 'عبارات مثبتة'),
      ]),
      TwoCol([
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('النشاط في آخر 7 أيام'),
          Row(children: [
            Icon(Icons.square, size: 10, color: cs.primary),
            const Text(' إشارة إلى صوت   ', style: TextStyle(fontSize: 12)),
            const Icon(Icons.square, size: 10, color: Colors.green),
            const Text(' صوت إلى إشارة', style: TextStyle(fontSize: 12)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
              height: 150,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final d in days)
                  Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Expanded(
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      FractionallySizedBox(heightFactor: (d.$2 / mx).clamp(.03, 1), child: Container(width: 12, decoration: BoxDecoration(color: cs.primary, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))))),
                      const SizedBox(width: 3),
                      FractionallySizedBox(heightFactor: (d.$3 / mx).clamp(.03, 1), child: Container(width: 12, decoration: const BoxDecoration(color: Colors.green, borderRadius: BorderRadius.vertical(top: Radius.circular(4))))),
                    ])),
                    const SizedBox(height: 4),
                    Text(wd[d.$1.weekday - 1].substring(0, 3), style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                  ])),
              ])),
        ])),
      ], [
        AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('تنبيهات'),
          for (final a in alerts)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [Icon(a.$1, color: a.$3, size: 20), const SizedBox(width: 8), Expanded(child: Text(a.$2))])),
          const SizedBox(height: 6),
          const H2('اختصارات'),
          Wrap(spacing: 8, children: [
            ActionChip(avatar: const Icon(Icons.sign_language, size: 18), label: const Text('ترجمة إشارة'), onPressed: () => navIndex.value = 1),
            ActionChip(avatar: const Icon(Icons.mic, size: 18), label: const Text('ترجمة صوت'), onPressed: () => navIndex.value = 2),
            ActionChip(avatar: const Icon(Icons.face, size: 18), label: const Text('الأفاتار'), onPressed: () => navIndex.value = 3),
          ]),
        ])),
      ]),
      AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Expanded(child: H2('آخر الترجمات')), TextButton(onPressed: () => navIndex.value = 4, child: const Text('عرض الكل'))]),
        if (app.history.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('لا توجد ترجمات بعد.')),
        for (final h in app.history.take(4))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(h.dir == 's2t' ? Icons.sign_language : Icons.mic, color: h.dir == 's2t' ? cs.primary : Colors.green),
            title: Text(h.text, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${dayLabel(h.ts)} ${fmtTime(h.ts)}'),
          ),
      ])),
    ]);
  }
}
