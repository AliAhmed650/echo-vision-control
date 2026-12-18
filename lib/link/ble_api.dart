import 'device_link.dart';

class BleFound {
  final String id, name;
  final int rssi;
  final Object? raw;
  const BleFound(this.id, this.name, this.rssi, this.raw);
}

abstract class BleApi {
  bool get supported;
  Stream<List<BleFound>> scan();
  Future<void> stopScan();
  DeviceLink link(BleFound f);
}
