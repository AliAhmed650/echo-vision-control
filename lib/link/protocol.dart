import 'dart:convert';
import '../data/signs.dart';

/// Messages are JSON objects, one per line ("\n"), UTF-8. See docs/PROTOCOL.md.
class Msg {
  static Map<String, dynamic> cmd(String a) => {'t': 'cmd', 'a': a}; // start | stop
  static Map<String, dynamic> mute(bool spk, bool mic) => {'t': 'mute', 'spk': spk, 'mic': mic};
  static Map<String, dynamic> find() => {'t': 'find'};
  static Map<String, dynamic> display(bool on) => {'t': 'display', 'on': on};
  static Map<String, dynamic> settings({required int bright, required bool subtitles, required double volume}) =>
      {'t': 'settings', 'bright': bright, 'subtitles': subtitles, 'vol': volume};
  static Map<String, dynamic> avatar(Map<String, dynamic> cfg) => {'t': 'avatar', 'cfg': cfg};
  static Map<String, dynamic> show(List<Unit> units, double speed, bool loop) => {
        't': 'show',
        'speed': speed,
        'loop': loop,
        'units': [
          for (final u in units) {'text': u.text, 'matched': u.matched, 'poses': u.poses}
        ],
      };
  static String encode(Map<String, dynamic> m) => '${jsonEncode(m)}\n';
}

/// Re-assembles newline-delimited JSON from arbitrary byte chunks (BLE splits messages).
class LineBuffer {
  final List<int> _buf = [];
  List<Map<String, dynamic>> add(List<int> chunk) {
    _buf.addAll(chunk);
    final out = <Map<String, dynamic>>[];
    int nl;
    while ((nl = _buf.indexOf(10)) >= 0) {
      final line = _buf.sublist(0, nl);
      _buf.removeRange(0, nl + 1);
      if (line.isEmpty) continue;
      try {
        final d = jsonDecode(utf8.decode(line, allowMalformed: true));
        if (d is Map<String, dynamic>) out.add(d);
      } catch (_) {}
    }
    if (_buf.length > 8192) _buf.clear();
    return out;
  }
}
