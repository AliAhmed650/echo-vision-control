import 'ble_api.dart';
import 'device_link.dart';

class _Stub implements BleApi {
  @override
  bool get supported => false;
  @override
  Stream<List<BleFound>> scan() => const Stream.empty();
  @override
  Future<void> stopScan() async {}
  @override
  DeviceLink link(BleFound f) => throw UnsupportedError('BLE is not available on this platform');
}

final BleApi ble = _Stub();
