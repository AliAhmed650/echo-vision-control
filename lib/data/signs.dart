import 'dart:ui';

/// Illustrative hand poses (not real Arabic Sign Language). Replace with real
/// animation data when the 3D avatar assets are ready.
class Pose {
  final Offset? a, b;
  final String h;
  const Pose({this.a, this.b, this.h = 'flat'});
}

const kRestA = Offset(142, 206);
const kRestB = Offset(58, 206);

const Map<String, Pose> kPoses = {
  'rest': Pose(),
  'forehead': Pose(a: Offset(110, 46)),
  'wave1': Pose(a: Offset(160, 66), h: 'open'),
  'wave2': Pose(a: Offset(174, 80), h: 'open'),
  'chin': Pose(a: Offset(108, 88)),
  'mouth': Pose(a: Offset(108, 82), h: 'fist'),
  'drink': Pose(a: Offset(112, 70), h: 'fist'),
  'chest': Pose(a: Offset(108, 132)),
  'chest2': Pose(a: Offset(116, 142)),
  'chestBoth': Pose(a: Offset(112, 134), b: Offset(88, 134), h: 'fist'),
  'forward': Pose(a: Offset(154, 150)),
  'forwardBoth': Pose(a: Offset(152, 146), b: Offset(48, 146), h: 'open'),
  'forwardWide': Pose(a: Offset(170, 132), b: Offset(30, 132), h: 'open'),
  'up': Pose(a: Offset(146, 36), h: 'open'),
  'upBoth': Pose(a: Offset(146, 40), b: Offset(54, 40), h: 'open'),
  'point': Pose(a: Offset(158, 128), h: 'point'),
  'pointShake': Pose(a: Offset(166, 136), h: 'point'),
  'pointSelf': Pose(a: Offset(108, 134), h: 'point'),
  'nod1': Pose(a: Offset(154, 118), h: 'fist'),
  'nod2': Pose(a: Offset(154, 142), h: 'fist'),
  'eat': Pose(a: Offset(110, 84)),
  'eat2': Pose(a: Offset(112, 96)),
  'belly': Pose(a: Offset(112, 172), b: Offset(88, 172)),
  'bellyL': Pose(a: Offset(100, 166)),
  'cross': Pose(a: Offset(84, 132), b: Offset(116, 132), h: 'fist'),
  'fs1': Pose(a: Offset(142, 120), h: 'fist'),
  'fs2': Pose(a: Offset(148, 112), h: 'point'),
  'fs3': Pose(a: Offset(140, 126), h: 'open'),
  'fs4': Pose(a: Offset(150, 122)),
  'fs5': Pose(a: Offset(144, 108), h: 'open'),
};

class Sign {
  final String ar, cat;
  final List<String> seq, alt;
  final String? egy;
  const Sign(this.ar, this.cat, this.seq, {this.alt = const [], this.egy});
}

const List<Sign> kSigns = [
  Sign('مرحبا', 'تحية', ['forehead', 'wave1', 'wave2'], alt: ['اهلا', 'هاي', 'اهلا وسهلا']),
  Sign('السلام عليكم', 'تحية', ['chest', 'forward', 'forwardBoth']),
  Sign('صباح الخير', 'تحية', ['up', 'forehead', 'wave1'], alt: ['صباح النور']),
  Sign('مع السلامة', 'تحية', ['wave1', 'wave2', 'wave1'], alt: ['سلام', 'باي']),
  Sign('شكرا', 'مجاملة', ['chin', 'forward'], alt: ['متشكر', 'تسلم', 'شكرا جزيلا', 'شكرا ليك']),
  Sign('من فضلك', 'مجاملة', ['chestBoth', 'forward'], alt: ['لو سمحت']),
  Sign('آسف', 'مجاملة', ['chest', 'chest2', 'chest'], alt: ['اسف', 'معليش', 'المعذره']),
  Sign('نعم', 'أساسية', ['nod1', 'nod2', 'nod1'], alt: ['ايوه', 'ايوا', 'اه', 'تمام']),
  Sign('لا', 'أساسية', ['point', 'pointShake', 'point'], alt: ['لأ']),
  Sign('أنا', 'أساسية', ['pointSelf']),
  Sign('أنت', 'أساسية', ['point'], alt: ['انتي']),
  Sign('اسمي', 'أساسية', ['pointSelf', 'chestBoth'], alt: ['انا اسمي']),
  Sign('كيف حالك', 'أساسية', ['forwardBoth', 'point'], alt: ['ازيك', 'عامل ايه', 'كيف الحال', 'ازاي حالك'], egy: 'ازيك'),
  Sign('بخير', 'أساسية', ['chest', 'forward'], alt: ['كويس', 'الحمد لله'], egy: 'تمام'),
  Sign('أريد', 'أساسية', ['forwardBoth', 'chestBoth'], alt: ['عايز', 'عايزه', 'اعوز'], egy: 'عايز'),
  Sign('أين', 'أسئلة', ['forwardBoth', 'forwardWide'], alt: ['فين'], egy: 'فين'),
  Sign('ماء', 'احتياجات', ['mouth', 'drink'], alt: ['مياه', 'ميه', 'مايه']),
  Sign('أكل', 'احتياجات', ['eat', 'eat2'], alt: ['طعام', 'وجبه']),
  Sign('حمام', 'احتياجات', ['chestBoth', 'belly'], alt: ['دوره المياه', 'تواليت']),
  Sign('أحتاج مساعدة', 'طوارئ', ['chestBoth', 'forwardBoth', 'upBoth'], alt: ['ساعدني', 'محتاج مساعده', 'النجده'], egy: 'محتاج مساعدة'),
  Sign('دكتور', 'طوارئ', ['bellyL', 'chest'], alt: ['طبيب', 'حكيم']),
  Sign('مستشفى', 'طوارئ', ['up', 'chestBoth']),
  Sign('تعبان', 'طوارئ', ['belly', 'bellyL'], alt: ['متعب', 'مريض', 'تعبانه']),
  Sign('أحبك', 'مجاملة', ['cross', 'forward'], alt: ['بحبك']),
];

String signText(Sign s, String lang) => (lang == 'egy' && s.egy != null) ? s.egy! : s.ar;

const _stop = {'و', 'في', 'من', 'الي', 'على', 'عن', 'ان', 'هذا', 'هذه', 'ده', 'دي', 'يا', 'ال'};

String normAr(String s) => s
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[إأآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\u0600-\u06FFa-zA-Z0-9\s]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

final Map<String, int> _lex = () {
  final m = <String, int>{};
  for (var i = 0; i < kSigns.length; i++) {
    m[normAr(kSigns[i].ar)] = i;
    for (final a in kSigns[i].alt) {
      m[normAr(a)] = i;
    }
  }
  return m;
}();

class Unit {
  final String text;
  final bool matched;
  final List<String> poses;
  const Unit(this.text, this.matched, this.poses);
}

/// Speech-to-sign "NLP": longest-phrase match, otherwise fingerspelling.
List<Unit> translateText(String text) {
  final w = normAr(text).split(' ').where((e) => e.isNotEmpty).toList();
  final units = <Unit>[];
  var i = 0;
  while (i < w.length) {
    var hit = -1, len = 0;
    for (var n = (w.length - i).clamp(1, 3); n >= 1; n--) {
      final k = w.sublist(i, i + n).join(' ');
      if (_lex.containsKey(k)) {
        hit = _lex[k]!;
        len = n;
        break;
      }
    }
    if (hit >= 0) {
      units.add(Unit(kSigns[hit].ar, true, kSigns[hit].seq));
      i += len;
    } else {
      if (!_stop.contains(w[i])) {
        final runes = w[i].runes.take(8).toList();
        units.add(Unit(w[i], false, [for (final r in runes) 'fs${1 + r % 5}']));
      }
      i++;
    }
  }
  return units;
}

/// Finds a sign index from a device message: {"i": 3} or {"ar": "شكرا"}.
int? signIndexFrom(Map<String, dynamic> m) {
  final i = m['i'];
  if (i is int && i >= 0 && i < kSigns.length) return i;
  final ar = m['ar'];
  if (ar is String) {
    final k = kSigns.indexWhere((s) => normAr(s.ar) == normAr(ar));
    if (k >= 0) return k;
  }
  return null;
}
