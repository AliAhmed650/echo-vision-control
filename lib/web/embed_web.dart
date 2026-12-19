import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

bool _ready = false;
final StreamController<Map<String, dynamic>> _msgs = StreamController.broadcast();

void _ensure() {
  if (_ready) return;
  _ready = true;
  ui_web.platformViewRegistry.registerViewFactory('signlab-iframe', (int id) {
    final f = web.HTMLIFrameElement()
      ..src = Uri.base.resolve('signlab/?embed=1').toString()
      ..allow = 'camera; microphone';
    f.style.border = 'none';
    f.style.width = '100%';
    f.style.height = '100%';
    return f;
  });
  web.window.addEventListener(
    'message',
    ((web.MessageEvent e) {
      final d = e.data.dartify();
      if (d is Map && d['source'] == 'echo-signlab') {
        _msgs.add(Map<String, dynamic>.from(d));
      }
    }).toJS,
  );
}

/// Sign Lab (camera + hand recognition) embedded as an iframe on the same site.
Widget signLabView() {
  _ensure();
  return const HtmlElementView(viewType: 'signlab-iframe');
}

Stream<Map<String, dynamic>> signLabMessages() {
  _ensure();
  return _msgs.stream;
}
