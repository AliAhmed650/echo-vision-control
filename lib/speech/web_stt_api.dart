/// Browser speech recognition (Web Speech API), started directly from a user tap.
abstract class WebStt {
  bool get supported;
  void start({
    required String lang,
    required void Function(String text, bool isFinal) onResult,
    required void Function(String error) onError,
    required void Function() onEnd,
  });
  void stop();
}
