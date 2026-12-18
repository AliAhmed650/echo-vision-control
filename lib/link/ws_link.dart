import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'device_link.dart';
import 'protocol.dart';

/// Wi-Fi link: WebSocket to the device (default port 81). One JSON message per frame.
class WsLink extends DeviceLink {
  final String host;
  WebSocketChannel? _ch;
  StreamSubscription? _sub;
  WsLink(this.host);

  @override
  String get label => 'Wi-Fi $host';

  @override
  Future<void> connect() async {
    state.value = LinkState.connecting;
    try {
      final h = host.trim();
      final uri = Uri.parse(h.contains('://') ? h : 'ws://${h.contains(':') ? h : '$h:81'}/');
      final ch = WebSocketChannel.connect(uri);
      _ch = ch;
      await ch.ready.timeout(const Duration(seconds: 6));
      _sub = ch.stream.listen((d) {
        try {
          final text = d is String ? d : utf8.decode(d as List<int>);
          for (final line in text.split('\n')) {
            if (line.trim().isEmpty) continue;
            final m = jsonDecode(line);
            if (m is Map<String, dynamic>) emit(m);
          }
        } catch (_) {}
      }, onDone: _closed, onError: (_) => _closed());
      state.value = LinkState.connected;
    } catch (_) {
      state.value = LinkState.disconnected;
      try {
        await _ch?.sink.close();
      } catch (_) {}
      rethrow;
    }
  }

  void _closed() {
    if (state.value != LinkState.disconnected) state.value = LinkState.disconnected;
  }

  @override
  Future<void> disconnect() async {
    await _sub?.cancel();
    try {
      await _ch?.sink.close();
    } catch (_) {}
    state.value = LinkState.disconnected;
  }

  @override
  Future<void> send(Map<String, dynamic> message) async {
    if (state.value != LinkState.connected) return;
    _ch?.sink.add(Msg.encode(message));
  }
}
