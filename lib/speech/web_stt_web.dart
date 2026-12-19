import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'web_stt_api.dart';

class _Web implements WebStt {
  JSObject? _rec;

  @override
  bool get supported => globalContext.has('SpeechRecognition') || globalContext.has('webkitSpeechRecognition');

  @override
  void start({
    required String lang,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String error) onError,
    required void Function() onEnd,
  }) {
    final name = globalContext.has('SpeechRecognition') ? 'SpeechRecognition' : 'webkitSpeechRecognition';
    final ctor = globalContext[name] as JSFunction;
    final rec = ctor.callAsConstructor<JSObject>();
    rec['lang'] = lang.toJS;
    rec['continuous'] = false.toJS;
    rec['interimResults'] = true.toJS;
    rec['onresult'] = ((JSObject e) {
      final results = e['results'] as JSObject;
      final len = (results['length'] as JSNumber).toDartInt;
      final sb = StringBuffer();
      var fin = false;
      for (var i = 0; i < len; i++) {
        final r = results.getProperty<JSObject>(i.toJS);
        final alt = r.getProperty<JSObject>(0.toJS);
        sb.write((alt['transcript'] as JSString).toDart);
        if ((r['isFinal'] as JSBoolean).toDart) fin = true;
      }
      onResult(sb.toString(), fin);
    }).toJS;
    rec['onerror'] = ((JSObject e) {
      onError((e['error'] as JSString).toDart);
    }).toJS;
    rec['onend'] = (() {
      onEnd();
    }).toJS;
    _rec = rec;
    rec.callMethod('start'.toJS);
  }

  @override
  void stop() {
    _rec?.callMethod('stop'.toJS);
  }
}

final WebStt webStt = _Web();
