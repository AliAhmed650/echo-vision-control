import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/signs.dart';
import '../state.dart';
import '../widgets/common.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _State();
}

class _State extends State<HistoryScreen> {
  String _f = 'all', _q = '';
  bool _favOnly = false, _confirm = false;

  List<HistoryItem> get _rows {
    final n = normAr(_q);
    return app.history
        .where((x) => (_f == 'all' || x.dir == _f) && (!_favOnly || x.fav) && (n.isEmpty || normAr(x.text).contains(n)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rows = _rows;
    final children = <Widget>[
      AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
            decoration: const InputDecoration(hintText: 'ابحث في السجل', prefixIcon: Icon(Icons.search), border: OutlineInputBorder(), isDense: true),
            onChanged: (v) => setState(() => _q = v)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'all', label: Text('الكل')),
              ButtonSegment(value: 's2t', label: Text('إشارة ← صوت')),
              ButtonSegment(value: 't2s', label: Text('صوت ← إشارة')),
            ],
            selected: {_f},
            onSelectionChanged: (s) => setState(() => _f = s.first),
          ),
          FilterChip(avatar: const Icon(Icons.star, size: 18), label: const Text('المفضلة'), selected: _favOnly, onSelected: (v) => setState(() => _favOnly = v)),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(
                    text: rows.map((x) => '${dayLabel(x.ts)} ${fmtTime(x.ts)} | ${x.dir == 's2t' ? 'إشارة→صوت' : 'صوت→إشارة'} | ${x.text}').join('\n')));
                toast(context, 'تم نسخ السجل');
              },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('نسخ المعروض كنص')),
          if (!_confirm)
            TextButton.icon(style: TextButton.styleFrom(foregroundColor: Colors.red), onPressed: () => setState(() => _confirm = true), icon: const Icon(Icons.delete_outline), label: const Text('مسح السجل'))
          else ...[
            const Text('حذف كل غير المفضّل؟'),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  app.update(() => app.history.removeWhere((x) => !x.fav));
                  setState(() => _confirm = false);
                  toast(context, 'تم مسح السجل');
                },
                child: const Text('نعم، احذف')),
            TextButton(onPressed: () => setState(() => _confirm = false), child: const Text('إلغاء')),
          ],
        ]),
      ])),
    ];
    if (rows.isEmpty) {
      children.add(const AppCard(child: Center(child: Padding(padding: EdgeInsets.all(20), child: Text('لا توجد نتائج مطابقة.')))));
    }
    String last = '';
    for (final x in rows) {
      final k = dayLabel(x.ts);
      if (k != last) {
        children.add(Padding(padding: const EdgeInsets.only(top: 4), child: Text(k, style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600))));
        last = k;
      }
      final s2t = x.dir == 's2t';
      children.add(AppCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
            backgroundColor: (s2t ? cs.primary : Colors.green).withValues(alpha: .15),
            child: Icon(s2t ? Icons.sign_language : Icons.mic, color: s2t ? cs.primary : Colors.green)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(x.text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          Wrap(spacing: 10, children: [
            Text(s2t ? 'إشارة إلى صوت' : 'صوت إلى إشارة', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            Text(fmtTime(x.ts), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            if (x.conf > 0) Text('ثقة ${(x.conf * 100).round()}%', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            if (x.demo) Text('مثال', style: TextStyle(fontSize: 12, color: cs.outline)),
          ]),
          Wrap(children: [
            IconButton(
                tooltip: 'مفضلة',
                onPressed: () => app.update(() => x.fav = !x.fav),
                icon: Icon(x.fav ? Icons.star : Icons.star_border, color: x.fav ? Colors.amber : null)),
            IconButton(
                tooltip: 'إعادة',
                onPressed: () {
                  if (s2t) {
                    app.speak(x.text);
                  } else {
                    app.pendingT2S = x.text;
                    navIndex.value = 2;
                  }
                },
                icon: Icon(s2t ? Icons.volume_up : Icons.play_arrow)),
            IconButton(
                tooltip: 'نسخ',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: x.text));
                  toast(context, 'تم النسخ');
                },
                icon: const Icon(Icons.copy, size: 20)),
            IconButton(tooltip: 'حذف', onPressed: () => app.update(() => app.history.remove(x)), icon: const Icon(Icons.delete_outline)),
          ]),
        ])),
      ])));
    }
    return AppPage('سجل الترجمة', '${app.history.length} ترجمة محفوظة${app.settings.saveHistory ? '' : ' · حفظ السجل متوقف من الإعدادات'}', children);
  }
}
