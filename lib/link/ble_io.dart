import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'ble_api.dart';
import 'device_link.dart';
import 'protocol.dart';

// Nordic UART Service (NUS): widely supported by ESP32 / nRF libraries.
final Guid _svcG = Guid('6e400001-b5a3-f393-e0a9-e50e24dcca9e');
final Guid _rxG = Guid('6e400002-b5a3-f393-e0a9-e50e24dcca9e'); // app -> device (write)
final Guid _txG = Guid('6e400003-b5a3-f393-e0a9-e50e24dcca9e'); // device -> app (notify)

class _Impl implements BleApi {
  @override
  bool get supported => true;

  @override
  Stream<List<BleFound>> scan() {
    final ctrl = StreamController<List<BleFound>>();
    StreamSubscription? sub;
    () async {
      try {
        sub = FlutterBluePlus.scanResults.listen((rs) {
          final list = <BleFound>[];
          for (final r in rs) {
            final n = r.device.platformName.isNotEmpty ? r.device.platformName : r.advertisementData.advName;
            if (n.isEmpty) continue;
            list.add(BleFound(r.device.remoteId.str, n, r.rssi, r.device));
          }
          list.sort((a, b) => b.rssi.compareTo(a.rssi));
          if (!ctrl.isClosed) ctrl.add(list);
        });
        await FlutterBluePlus.startScan(timeout: const Duration(seconds: 6));
        await FlutterBluePlus.isScanning.where((s) => s == false).first;
      } catch (e) {
        if (!ctrl.isClosed) ctrl.addError(e);
      } finally {
        await sub?.cancel();
        await ctrl.close();
      }
    }();
    return ctrl.stream;
  }

  @override
  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  @override
  DeviceLink link(BleFound f) => _BleLink(f.raw as BluetoothDevice, f.name);
}

class _BleLink extends DeviceLink {
  final BluetoothDevice device;
  final String name;
  BluetoothCharacteristic? _rx, _tx;
  StreamSubscription? _valSub, _connSub;
  final _buf = LineBuffer();
  _BleLink(this.device, this.name);

  @override
  String get label => 'BLE $name';

  @override
  Future<void> connect() async {
    state.value = LinkState.connecting;
    try {
      await device.connect(timeout: const Duration(seconds: 10));
      final services = await device.discoverServices();
      final svc = services.firstWhere((s) => s.uuid == _svcG, orElse: () => throw StateError('الجهاز مش بيدعم خدمة Echo Vision (NUS)'));
      for (final c in svc.characteristics) {
        if (c.uuid == _rxG) _rx = c;
        if (c.uuid == _txG) _tx = c;
      }
      if (_rx == null || _tx == null) throw StateError('خصائص الاتصال ناقصة في الجهاز');
      await _tx!.setNotifyValue(true);
      _valSub = _tx!.onValueReceived.listen((v) {
        for (final m in _buf.add(v)) {
          emit(m);
        }
      });
      _connSub = device.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected && state.value != LinkState.disconnected) {
          state.value = LinkState.disconnected;
        }
      });
      state.value = LinkState.connected;
    } catch (_) {
      state.value = LinkState.disconnected;
      try {
        await device.disconnect();
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> disconnect() async {
    await _valSub?.cancel();
    await _connSub?.cancel();
    try {
      await device.disconnect();
    } catch (_) {}
    state.value = LinkState.disconnected;
  }

  @override
  Future<void> send(Map<String, dynamic> message) async {
    final rx = _rx;
    if (rx == null || state.value != LinkState.connected) return;
    final bytes = utf8.encode(Msg.encode(message));
    // 20-byte chunks work with the default BLE MTU; the device re-assembles on '\n'.
    for (var i = 0; i < bytes.length; i += 20) {
      final end = (i + 20 < bytes.length) ? i + 20 : bytes.length;
      await rx.write(bytes.sublist(i, end));
    }
  }
}

final BleApi ble = _Impl();
