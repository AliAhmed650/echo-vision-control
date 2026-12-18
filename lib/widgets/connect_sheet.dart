import 'dart:async';
import 'package:flutter/material.dart';
import '../link/ble.dart';
import '../link/device_link.dart';
import '../link/ws_link.dart';
import '../state.dart';
import 'common.dart';

Future<void> showConnectSheet(BuildContext context, bool isBrooch) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _ConnectSheet(isBrooch)),
  );
}

class _ConnectSheet extends StatefulWidget {
  final bool isBrooch;
  const _ConnectSheet(this.isBrooch);
  @override
  State<_ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends State<_ConnectSheet> {
  String _mode = ble.supported ? 'ble' : 'wifi';
  List<BleFound> _found = [];
  bool _scanning = false, _busy = false;
  String? _error;
  StreamSubscription<List<BleFound>>? _sub;
  final _ip = TextEditingController();

  String get _name => widget.isBrooch ? 'البروش' : 'النظارة';

  @override
  void dispose() {
    _sub?.cancel();
    ble.stopScan();
    _ip.dispose();
    super.dispose();
  }

  void _scan() {
    setState(() {
      _scanning = true;
      _error = null;
      _found = [];
    });
    _sub?.cancel();
    _sub = ble.scan().listen(
      (l) => setState(() => _found = l),
      onError: (e) => setState(() {
        _error = 'تعذر البحث. اتأكد إن البلوتوث والموقع شغالين وإنك سمحت بالأذونات.\n$e';
        _scanning = false;
      }),
      onDone: () => setState(() => _scanning = false),
    );
  }

  Future<void> _connect(DeviceLink link) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ble.stopScan();
      await app.attach(widget.isBrooch, link);
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, 'تم الاتصال بـ$_name');
    } catch (e) {
      if (mounted) setState(() => _error = 'فشل الاتصال: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('اتصال بـ$_name', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'ble', label: const Text('بلوتوث'), enabled: ble.supported),
              const ButtonSegment(value: 'wifi', label: Text('واي فاي')),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 12),
          if (_mode == 'ble') ...[
            FilledButton.icon(
                onPressed: _scanning || _busy ? null : _scan,
                icon: _scanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.bluetooth_searching),
                label: Text(_scanning ? 'جاري البحث...' : 'بحث عن أجهزة')),
            const SizedBox(height: 8),
            if (_found.isEmpty && !_scanning)
              Text('اضغط بحث وهتظهر الأجهزة القريبة. لازم الجهاز يكون شغال ويعمل Advertise.', style: TextStyle(color: cs.onSurfaceVariant)),
            for (final f in _found)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bluetooth),
                title: Text(f.name),
                subtitle: Text('${f.id} · ${f.rssi} dBm'),
                trailing: const Icon(Icons.chevron_left),
                onTap: _busy ? null : () => _connect(ble.link(f)),
              ),
          ] else ...[
            TextField(
              controller: _ip,
              keyboardType: TextInputType.url,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'عنوان الجهاز (IP)', hintText: '192.168.1.50  أو  192.168.1.50:81', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
                onPressed: _busy ? null : () => _ip.text.trim().isEmpty ? setState(() => _error = 'اكتب عنوان الجهاز') : _connect(WsLink(_ip.text)),
                icon: const Icon(Icons.wifi),
                label: Text(_busy ? 'جاري الاتصال...' : 'اتصال')),
            const SizedBox(height: 4),
            Text('الموبايل والجهاز لازم يكونوا على نفس شبكة الواي فاي. المنفذ الافتراضي 81.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          ],
          if (!ble.supported)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('البلوتوث مش متاح في نسخة الويب. استخدم تطبيق الأندرويد.', style: TextStyle(color: cs.error))),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: cs.error))),
          const Divider(height: 28),
          TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                toast(context, app.setDevice(widget.isBrooch, true));
              },
              child: const Text('استخدام وضع المحاكاة (من غير جهاز حقيقي)')),
        ]),
      ),
    );
  }
}
