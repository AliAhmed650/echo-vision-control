import 'dart:async';
import 'package:flutter/foundation.dart';

enum LinkState { disconnected, connecting, connected }

/// A connection to one physical device (brooch or glasses), over BLE or Wi-Fi.
abstract class DeviceLink {
  final ValueNotifier<LinkState> state = ValueNotifier(LinkState.disconnected);
  final StreamController<Map<String, dynamic>> _msgs = StreamController.broadcast();
  Stream<Map<String, dynamic>> get messages => _msgs.stream;

  String get label;
  Future<void> connect();
  Future<void> disconnect();
  Future<void> send(Map<String, dynamic> message);

  @protected
  void emit(Map<String, dynamic> m) {
    if (!_msgs.isClosed) _msgs.add(m);
  }
}
