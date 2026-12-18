import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  String outLang = 'msa', theme = 'system';
  double rate = 1, pitch = 1, volume = 1, threshold = 0.7, glassesBright = 70;
  bool autoSpeak = true, haptics = true, showLandmarks = true, subtitles = true, saveHistory = true, loopPlayback = false;
  int lowBatt = 20, retention = 30;

  Map<String, dynamic> toJson() => {
        'outLang': outLang, 'theme': theme, 'rate': rate, 'pitch': pitch, 'volume': volume,
        'threshold': threshold, 'glassesBright': glassesBright, 'autoSpeak': autoSpeak,
        'haptics': haptics, 'showLandmarks': showLandmarks, 'subtitles': subtitles,
        'saveHistory': saveHistory, 'loopPlayback': loopPlayback, 'lowBatt': lowBatt, 'retention': retention,
      };
  void load(Map<String, dynamic> m) {
    outLang = m['outLang'] ?? outLang; theme = m['theme'] ?? theme;
    rate = (m['rate'] ?? rate).toDouble(); pitch = (m['pitch'] ?? pitch).toDouble();
    volume = (m['volume'] ?? volume).toDouble(); threshold = (m['threshold'] ?? threshold).toDouble();
    glassesBright = (m['glassesBright'] ?? glassesBright).toDouble();
    autoSpeak = m['autoSpeak'] ?? autoSpeak; haptics = m['haptics'] ?? haptics;
    showLandmarks = m['showLandmarks'] ?? showLandmarks; subtitles = m['subtitles'] ?? subtitles;
    saveHistory = m['saveHistory'] ?? saveHistory; loopPlayback = m['loopPlayback'] ?? loopPlayback;
    lowBatt = m['lowBatt'] ?? lowBatt; retention = m['retention'] ?? retention;
  }
  void reset() => load(AppSettings().toJson());
}

class AvatarConfig {
  int skin = 0xFFE0AC82, hair = 0xFF2B2320, outfit = 0xFF2C68CC, bg = 0xFFDCE8F6;
  String style = 'short', view = 'full';
  double size = 100, speed = 1;
  bool glow = true, hudFrame = true;

  Map<String, dynamic> toJson() => {
        'skin': skin, 'hair': hair, 'outfit': outfit, 'bg': bg, 'style': style, 'view': view,
        'size': size, 'speed': speed, 'glow': glow, 'hudFrame': hudFrame,
      };
  void load(Map<String, dynamic> m) {
    skin = m['skin'] ?? skin; hair = m['hair'] ?? hair; outfit = m['outfit'] ?? outfit; bg = m['bg'] ?? bg;
    style = m['style'] ?? style; view = m['view'] ?? view;
    size = (m['size'] ?? size).toDouble(); speed = (m['speed'] ?? speed).toDouble();
    glow = m['glow'] ?? glow; hudFrame = m['hudFrame'] ?? hudFrame;
  }
  AvatarConfig copy() => AvatarConfig()..load(toJson());
  void reset() => load(AvatarConfig().toJson());
}

class AvatarPreset {
  final String name;
  final AvatarConfig cfg;
  AvatarPreset(this.name, this.cfg);
}

class Device {
  bool on = true, display = true;
  double battery;
  int signal;
  String fw;
  Device(this.battery, this.signal, this.fw);
  Map<String, dynamic> toJson() => {'on': on, 'display': display, 'battery': battery};
  void load(Map<String, dynamic> m) {
    on = m['on'] ?? on; display = m['display'] ?? display; battery = (m['battery'] ?? battery).toDouble();
  }
}

class HistoryItem {
  final String id, dir, text; // dir: 's2t' | 't2s'
  final double conf;
  final int ms;
  final DateTime ts;
  bool fav, demo;
  HistoryItem(this.id, this.dir, this.text, this.conf, this.ms, this.ts, {this.fav = false, this.demo = false});
  Map<String, dynamic> toJson() => {
        'id': id, 'dir': dir, 'text': text, 'conf': conf, 'ms': ms,
        'ts': ts.millisecondsSinceEpoch, 'fav': fav, 'demo': demo,
      };
  factory HistoryItem.fromJson(Map<String, dynamic> m) => HistoryItem(
        m['id'], m['dir'], m['text'], (m['conf'] ?? 0).toDouble(), m['ms'] ?? 0,
        DateTime.fromMillisecondsSinceEpoch(m['ts']), fav: m['fav'] ?? false, demo: m['demo'] ?? false);
}

final AppState app = AppState();

class AppState extends ChangeNotifier {
  final settings = AppSettings();
  final avatar = AvatarConfig();
  List<AvatarPreset> presets = [AvatarPreset('الافتراضي', AvatarConfig())];
  final brooch = Device(82, 4, '1.2.0');
  final glasses = Device(64, 3, '1.1.4');
  List<HistoryItem> history = [];
  bool running = false, mutedSpk = false, mutedMic = false;
  DateTime? since;
  String? pendingT2S;

  late SharedPreferences _p;
  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<bool> speaking = ValueNotifier(false);
  Timer? _batt, _speakT;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    _read('settings', (m) => settings.load(m));
    _read('avatar', (m) => avatar.load(m));
    _read('brooch', (m) => brooch.load(m));
    _read('glasses', (m) => glasses.load(m));
    mutedSpk = _p.getBool('mutedSpk') ?? false;
    mutedMic = _p.getBool('mutedMic') ?? false;
    final ps = _p.getString('presets');
    if (ps != null) {
      try {
        presets = (jsonDecode(ps) as List).map((e) => AvatarPreset(e['name'], AvatarConfig()..load(e['cfg']))).toList();
      } catch (_) {}
    }
    final hs = _p.getString('history');
    if (hs != null) {
      try {
        history = (jsonDecode(hs) as List).map((e) => HistoryItem.fromJson(e)).toList();
      } catch (_) {}
    } else {
      history = _seed();
    }
    _tts.setCompletionHandler(() => speaking.value = false);
    _tts.setErrorHandler((_) => speaking.value = false);
    _batt = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!running) return;
      for (final d in [brooch, glasses]) {
        if (d.on) d.battery = (d.battery - .15).clamp(1, 100);
      }
      save();
    });
  }

  void _read(String k, void Function(Map<String, dynamic>) f) {
    final s = _p.getString(k);
    if (s == null) return;
    try {
      f(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {}
  }

  List<HistoryItem> _seed() {
    final now = DateTime.now();
    const rows = [
      ['s2t', 'مرحبا أنا اسمي علي', .93, 2.0, 310], ['t2s', 'كيف حالك', 0.0, 2.2, 0],
      ['s2t', 'أحتاج مساعدة', .88, 5.0, 280], ['t2s', 'أين الحمام', 0.0, 7.0, 0],
      ['s2t', 'شكرا', .97, 26.0, 250], ['s2t', 'أريد ماء', .81, 27.0, 330],
      ['t2s', 'صباح الخير', 0.0, 30.0, 0], ['s2t', 'نعم أنا بخير', .9, 50.0, 300],
      ['t2s', 'دكتور مستشفى', 0.0, 52.0, 0], ['s2t', 'مع السلامة', .95, 75.0, 260],
      ['t2s', 'شكرا من فضلك', 0.0, 78.0, 0], ['s2t', 'أين دكتور', .79, 99.0, 340],
      ['t2s', 'أنا تعبان', 0.0, 121.0, 0], ['s2t', 'أحبك', .92, 146.0, 270],
    ];
    var i = 0;
    return [
      for (final r in rows)
        HistoryItem('d${i++}', r[0] as String, r[1] as String, (r[2] as num).toDouble(), r[4] as int,
            now.subtract(Duration(minutes: ((r[3] as double) * 60).round())), fav: i == 3, demo: true)
    ];
  }

  /// Persist everything and rebuild listeners.
  void save() {
    _p.setString('settings', jsonEncode(settings.toJson()));
    _p.setString('avatar', jsonEncode(avatar.toJson()));
    _p.setString('brooch', jsonEncode(brooch.toJson()));
    _p.setString('glasses', jsonEncode(glasses.toJson()));
    _p.setBool('mutedSpk', mutedSpk);
    _p.setBool('mutedMic', mutedMic);
    _p.setString('presets', jsonEncode([for (final x in presets) {'name': x.name, 'cfg': x.cfg.toJson()}]));
    _p.setString('history', jsonEncode([for (final h in history) h.toJson()]));
    notifyListeners();
  }

  void update(VoidCallback fn) {
    fn();
    save();
  }

  String toggleSystem() {
    if (!running) {
      if (!brooch.on) return 'البروش غير متصل. وصّله أولاً.';
      running = true;
      since = DateTime.now();
      save();
      return 'تم تشغيل النظام';
    }
    running = false;
    since = null;
    save();
    return 'تم إيقاف النظام';
  }

  String setDevice(bool isBrooch, bool on) {
    (isBrooch ? brooch : glasses).on = on;
    var msg = on ? 'تم الاتصال' : 'تم الفصل';
    if (isBrooch && !on && running) {
      running = false;
      since = null;
      msg = 'تم إيقاف النظام لأن البروش انفصل';
    }
    save();
    return msg;
  }

  void addHistory(String dir, String text, double conf, int ms) {
    if (!settings.saveHistory || text.trim().isEmpty) return;
    history.insert(0, HistoryItem('h${DateTime.now().microsecondsSinceEpoch}', dir, text, conf, ms, DateTime.now()));
    if (history.length > 300) history = history.sublist(0, 300);
    save();
  }

  void pruneHistory() {
    final cut = DateTime.now().subtract(Duration(days: settings.retention));
    history.removeWhere((h) => !h.fav && h.ts.isBefore(cut));
    save();
  }

  Future<String?> speak(String text) async {
    if (mutedSpk) return 'سماعة البروش مكتومة';
    speaking.value = true;
    _speakT?.cancel();
    _speakT = Timer(Duration(milliseconds: 800 + text.length * 90), () => speaking.value = false);
    try {
      await _tts.setLanguage(settings.outLang == 'egy' ? 'ar-EG' : 'ar-SA');
      await _tts.setSpeechRate((settings.rate * 0.5).clamp(0.1, 1.0));
      await _tts.setPitch(settings.pitch);
      await _tts.setVolume(settings.volume);
      await _tts.speak(text);
    } catch (_) {
      speaking.value = false;
      return 'النطق غير متاح على هذا الجهاز';
    }
    return null;
  }

  Future<void> stopSpeak() async {
    _speakT?.cancel();
    speaking.value = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
