import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'auth/auth_service.dart';
import 'data/signs.dart';
import 'link/device_link.dart';
import 'link/protocol.dart';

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
  bool linked = false; // true when connected to a real device (BLE / Wi-Fi)
  String linkLabel = '';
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
  String? uid, email; // signed-in user: every stored value belongs to this account
  Timer? _pushT;
  String _lastPushed = '';

  late SharedPreferences _p;
  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<bool> speaking = ValueNotifier(false);
  Timer? _batt, _speakT;

  String _k(String k) => uid == null ? k : 'u.$uid.$k';

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    _tts.setCompletionHandler(() => speaking.value = false);
    _tts.setErrorHandler((_) => speaking.value = false);
    _batt = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!running) return;
      for (final d in [brooch, glasses]) {
        if (d.on && !d.linked) d.battery = (d.battery - .15).clamp(1, 100);
      }
      save();
    });
  }

  void _read(String k, void Function(Map<String, dynamic>) f) {
    final s = _p.getString(_k(k));
    if (s == null) return;
    try {
      f(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {}
  }

  /// Everything that belongs to one account, as plain JSON.
  Map<String, dynamic> exportData() => {
        'settings': settings.toJson(),
        'avatar': avatar.toJson(),
        'brooch': brooch.toJson(),
        'glasses': glasses.toJson(),
        'mutedSpk': mutedSpk,
        'mutedMic': mutedMic,
        'presets': [for (final x in presets) {'name': x.name, 'cfg': x.cfg.toJson()}],
        'history': [for (final h in history) h.toJson()],
      };

  void importData(Map<String, dynamic> m) {
    void sec(String k, void Function(Map<String, dynamic>) f) {
      try {
        final v = m[k];
        if (v is Map) f(Map<String, dynamic>.from(v));
      } catch (_) {}
    }

    sec('settings', settings.load);
    sec('avatar', avatar.load);
    sec('brooch', brooch.load);
    sec('glasses', glasses.load);
    mutedSpk = m['mutedSpk'] ?? false;
    mutedMic = m['mutedMic'] ?? false;
    try {
      final ps = m['presets'];
      if (ps is List && ps.isNotEmpty) {
        presets = [for (final e in ps) AvatarPreset(e['name'], AvatarConfig()..load(Map<String, dynamic>.from(e['cfg'])))];
      }
    } catch (_) {}
    try {
      final hs = m['history'];
      if (hs is List) history = [for (final e in hs) HistoryItem.fromJson(Map<String, dynamic>.from(e))];
    } catch (_) {}
  }

  /// Back to a brand-new, unused state.
  void _resetData() {
    settings.reset();
    avatar.reset();
    presets = [AvatarPreset('الافتراضي', AvatarConfig())];
    brooch..on = true..display = true..battery = 82;
    glasses..on = true..display = true..battery = 64;
    history = [];
    mutedSpk = mutedMic = false;
    running = false;
    since = null;
    pendingT2S = null;
  }

  void _loadLocal() {
    _read('settings', settings.load);
    _read('avatar', avatar.load);
    _read('brooch', brooch.load);
    _read('glasses', glasses.load);
    mutedSpk = _p.getBool(_k('mutedSpk')) ?? false;
    mutedMic = _p.getBool(_k('mutedMic')) ?? false;
    final ps = _p.getString(_k('presets'));
    if (ps != null) {
      try {
        presets = (jsonDecode(ps) as List).map((e) => AvatarPreset(e['name'], AvatarConfig()..load(e['cfg']))).toList();
      } catch (_) {}
    }
    final hs = _p.getString(_k('history'));
    if (hs != null) {
      try {
        history = (jsonDecode(hs) as List).map((e) => HistoryItem.fromJson(e)).toList();
      } catch (_) {}
    }
  }

  /// A user signed in: show only that user's data (cloud copy first, then the local copy, else brand new).
  Future<void> startSession(String id, String mail) async {
    uid = id;
    email = mail;
    _resetData();
    Map<String, dynamic>? cloud;
    var online = true;
    try {
      cloud = await auth.pull();
    } catch (_) {
      online = false;
    }
    if (cloud != null) {
      importData(cloud);
    } else {
      _loadLocal();
    }
    _lastPushed = online && cloud != null ? jsonEncode(cloud) : '';
    save();
  }

  /// The user signed out: push pending changes, drop every trace of their data from memory.
  Future<void> endSession() async {
    _pushT?.cancel();
    try {
      await _push();
    } catch (_) {}
    await detach(true, notify: false);
    await detach(false, notify: false);
    uid = null;
    email = null;
    _resetData();
    _lastPushed = '';
    notifyListeners();
  }

  Future<void> _push() async {
    if (uid == null) return;
    final data = exportData();
    final j = jsonEncode(data);
    if (j == _lastPushed) return;
    await auth.push(data);
    _lastPushed = j;
  }

  /// Persist everything and rebuild listeners.
  void save() {
    if (uid != null) {
      _p.setString(_k('settings'), jsonEncode(settings.toJson()));
      _p.setString(_k('avatar'), jsonEncode(avatar.toJson()));
      _p.setString(_k('brooch'), jsonEncode(brooch.toJson()));
      _p.setString(_k('glasses'), jsonEncode(glasses.toJson()));
      _p.setBool(_k('mutedSpk'), mutedSpk);
      _p.setBool(_k('mutedMic'), mutedMic);
      _p.setString(_k('presets'), jsonEncode([for (final x in presets) {'name': x.name, 'cfg': x.cfg.toJson()}]));
      _p.setString(_k('history'), jsonEncode([for (final h in history) h.toJson()]));
      _pushT?.cancel();
      _pushT = Timer(const Duration(seconds: 3), () async {
        try {
          await _push();
        } catch (_) {}
      });
    }
    notifyListeners();
  }

  void update(VoidCallback fn) {
    fn();
    save();
  }

  // ---------- real device links (BLE / Wi-Fi) ----------
  final Map<bool, _Slot> _slots = {true: _Slot(), false: _Slot()};
  final incomingSign = StreamController<Map<String, dynamic>>.broadcast();
  final incomingSpeech = StreamController<Map<String, dynamic>>.broadcast();

  Device dev(bool isBrooch) => isBrooch ? brooch : glasses;
  DeviceLink? linkOf(bool isBrooch) => _slots[isBrooch]!.link;
  bool _ready(bool isBrooch) => linkOf(isBrooch)?.state.value == LinkState.connected;

  void _send(bool isBrooch, Map<String, dynamic> m) {
    if (_ready(isBrooch)) linkOf(isBrooch)!.send(m);
  }

  void _broadcast(Map<String, dynamic> m) {
    _send(true, m);
    _send(false, m);
  }

  Future<void> attach(bool isBrooch, DeviceLink l) async {
    await detach(isBrooch, notify: false);
    final slot = _slots[isBrooch]!;
    final d = dev(isBrooch);
    slot.link = l;
    slot.listener = () {
      final st = l.state.value;
      if (st == LinkState.connected) {
        d.on = true;
        d.linked = true;
        d.linkLabel = l.label;
        l.send(Msg.cmd(running ? 'start' : 'stop'));
        save();
      } else if (st == LinkState.disconnected && slot.link == l) {
        d.on = false;
        d.linked = false;
        d.linkLabel = '';
        if (isBrooch && running) {
          running = false;
          since = null;
        }
        slot.link = null;
        save();
      }
    };
    l.state.addListener(slot.listener!);
    slot.sub = l.messages.listen((m) => _onMsg(isBrooch, m));
    try {
      await l.connect();
    } catch (_) {
      l.state.removeListener(slot.listener!);
      await slot.sub?.cancel();
      slot.link = null;
      slot.sub = null;
      slot.listener = null;
      d.on = false;
      d.linked = false;
      save();
      rethrow;
    }
  }

  Future<void> detach(bool isBrooch, {bool notify = true}) async {
    final slot = _slots[isBrooch]!;
    final l = slot.link;
    if (l == null) return;
    if (slot.listener != null) l.state.removeListener(slot.listener!);
    await slot.sub?.cancel();
    slot.link = null;
    slot.sub = null;
    slot.listener = null;
    try {
      await l.disconnect();
    } catch (_) {}
    final d = dev(isBrooch);
    d.on = false;
    d.linked = false;
    d.linkLabel = '';
    if (isBrooch && running) {
      running = false;
      since = null;
    }
    if (notify) save();
  }

  void _onMsg(bool isBrooch, Map<String, dynamic> m) {
    final d = dev(isBrooch);
    switch (m['t']) {
      case 'status':
        if (m['batt'] is num) d.battery = (m['batt'] as num).toDouble().clamp(0, 100).toDouble();
        if (m['sig'] is num) d.signal = (m['sig'] as num).toInt().clamp(0, 4).toInt();
        if (m['fw'] is String) d.fw = m['fw'] as String;
        save();
      case 'sign':
        if (incomingSign.hasListener) {
          incomingSign.add(m); // the sign-to-speech screen is open and handles it
        } else {
          _signHeadless(m);
        }
      case 'speech':
        final text = (m['text'] ?? '').toString().trim();
        if (text.isEmpty || !running) return;
        addHistory('t2s', text, 0, 0);
        sendToGlasses(Msg.show(translateText(text), avatar.speed, false));
        incomingSpeech.add(m);
    }
  }

  void _signHeadless(Map<String, dynamic> m) {
    if (!running) return;
    final i = signIndexFrom(m);
    if (i == null) return;
    final conf = (m['conf'] is num) ? (m['conf'] as num).toDouble() : 1.0;
    if (conf < settings.threshold) return;
    final text = signText(kSigns[i], settings.outLang);
    if (settings.autoSpeak) speak(text);
    addHistory('s2t', text, conf, (m['ms'] is num) ? (m['ms'] as num).toInt() : 0);
  }

  String toggleSystem() {
    if (!running) {
      if (!brooch.on) return 'البروش غير متصل. وصّله أولاً.';
      running = true;
      since = DateTime.now();
    } else {
      running = false;
      since = null;
    }
    _broadcast(Msg.cmd(running ? 'start' : 'stop'));
    save();
    return running ? 'تم تشغيل النظام' : 'تم إيقاف النظام';
  }

  /// Simulated on/off, or disconnect when a real link exists.
  String setDevice(bool isBrooch, bool on) {
    if (!on && linkOf(isBrooch) != null) {
      detach(isBrooch);
      return 'تم الفصل';
    }
    dev(isBrooch).on = on;
    var msg = on ? 'تم الاتصال (وضع المحاكاة)' : 'تم الفصل';
    if (isBrooch && !on && running) {
      running = false;
      since = null;
      msg = 'تم إيقاف النظام لأن البروش انفصل';
    }
    save();
    return msg;
  }

  void setMute({bool? spk, bool? mic}) {
    if (spk != null) mutedSpk = spk;
    if (mic != null) mutedMic = mic;
    _send(true, Msg.mute(mutedSpk, mutedMic));
    save();
  }

  void setGlassesDisplay(bool on) {
    glasses.display = on;
    _send(false, Msg.display(on));
    save();
  }

  void pushGlassesSettings() {
    _send(false, Msg.settings(bright: settings.glassesBright.round(), subtitles: settings.subtitles, volume: settings.volume));
  }

  String findGlasses() {
    if (_ready(false)) {
      _send(false, Msg.find());
      return 'النظارة تصدر صوتاً الآن';
    }
    return glasses.on ? 'النظارة في وضع المحاكاة' : 'النظارة غير متصلة';
  }

  String sendToGlasses(Map<String, dynamic> m) {
    if (_ready(false)) {
      _send(false, m);
      return 'تم الإرسال إلى النظارة';
    }
    return glasses.on ? 'تم الإرسال (وضع المحاكاة)' : 'النظارة غير متصلة';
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

class _Slot {
  DeviceLink? link;
  StreamSubscription<Map<String, dynamic>>? sub;
  VoidCallback? listener;
}
