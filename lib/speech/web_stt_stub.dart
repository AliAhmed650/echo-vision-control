import 'web_stt_api.dart';

class _Stub implements WebStt {
  @override
  bool get supported => false;
  @override
  void start({required String lang, required void Function(String text, bool isFinal) onResult, required void Function(String error) onError, required void Function() onEnd}) {}
  @override
  void stop() {}
}

final WebStt webStt = _Stub();
