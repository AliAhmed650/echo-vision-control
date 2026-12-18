import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
}

String two(int n) => n.toString().padLeft(2, '0');
String fmtTime(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String dayLabel(DateTime d) {
  final n = DateTime.now();
  final diff = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  return '${days[d.weekday - 1]} ${d.day}/${d.month}';
}

class AppCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  const AppCard({super.key, required this.child, this.color});
  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: color ?? Theme.of(context).colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );
}

class H2 extends StatelessWidget {
  final String text;
  const H2(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)));
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class SwitchRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SwitchRow(this.title, this.value, this.onChanged, {super.key, this.subtitle});
  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: onChanged,
      );
}

class SliderRow extends StatelessWidget {
  final String title, valueLabel;
  final String? subtitle;
  final double value, min, max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  const SliderRow(this.title, this.value, this.min, this.max, this.valueLabel, this.onChanged,
      {super.key, this.subtitle, this.divisions});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title)),
          Text(valueLabel, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
        if (subtitle != null)
          Text(subtitle!, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
      ]);
}

/// Screen scaffold: title, subtitle, and content with a max width.
class AppPage extends StatelessWidget {
  final String title, sub;
  final List<Widget> children;
  const AppPage(this.title, this.sub, this.children, {super.key});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(sub, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 14), child: c),
          ]),
        ),
      );
}

/// Two columns on wide screens, a single column on phones.
class TwoCol extends StatelessWidget {
  final List<Widget> left, right;
  const TwoCol(this.left, this.right, {super.key});
  Widget _col(List<Widget> w) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in w) Padding(padding: const EdgeInsets.only(bottom: 14), child: x)
      ]);
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).size.width >= 820) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _col(left)),
        const SizedBox(width: 14),
        Expanded(child: _col(right)),
      ]);
    }
    return _col([...left, ...right]);
  }
}

class StoppedBanner extends StatelessWidget {
  final VoidCallback onStart;
  const StoppedBanner(this.onStart, {super.key});
  @override
  Widget build(BuildContext context) => AppCard(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded),
          const SizedBox(width: 10),
          const Expanded(child: Text('النظام متوقف. شغّله لبدء الترجمة.')),
          FilledButton(onPressed: onStart, child: const Text('تشغيل')),
        ]),
      );
}

/// Index of the selected tab (0..5); screens can jump to another tab.
final ValueNotifier<int> navIndex = ValueNotifier<int>(0);
