import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

const kMonths = [
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند',
];

const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

/// تبدیل ارقام لاتین به فارسی
String toFa(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => _faDigits[int.parse(m[0]!)]);

/// تبدیل ارقام فارسی و عربی به لاتین
String toEn(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(r - 0x06F0 + 48);
    } else if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(r - 0x0660 + 48);
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

/// خواندن عدد از متن (پشتیبانی از ارقام فارسی و جداکننده هزارگان)
double parseNum(String s) {
  final t = toEn(s)
      .replaceAll(RegExp(r'[,٬،\s]'), '')
      .replaceAll('٫', '.');
  return double.tryParse(t) ?? 0;
}

/// نمایش عدد با جداکننده هزارگان (لاتین)
String fmtNum(double v) {
  if (v.isNaN || v.isInfinite) return '0';
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final ip = parts[0];
  final fp = parts[1].replaceFirst(RegExp(r'0+$'), '');
  final g = StringBuffer();
  for (var i = 0; i < ip.length; i++) {
    if (i > 0 && (ip.length - i) % 3 == 0) g.write(',');
    g.write(ip[i]);
  }
  final out = fp.isEmpty ? g.toString() : '${g.toString()}.$fp';
  return neg ? '-$out' : out;
}

// ---------------- عدد به حروف ----------------
const _ones = [
  '', 'یک', 'دو', 'سه', 'چهار', 'پنج', 'شش', 'هفت', 'هشت', 'نه', 'ده',
  'یازده', 'دوازده', 'سیزده', 'چهارده', 'پانزده', 'شانزده', 'هفده', 'هجده',
  'نوزده'
];
const _tens = [
  '', '', 'بیست', 'سی', 'چهل', 'پنجاه', 'شصت', 'هفتاد', 'هشتاد', 'نود'
];
const _hund = [
  '', 'یکصد', 'دویست', 'سیصد', 'چهارصد', 'پانصد', 'ششصد', 'هفتصد', 'هشتصد',
  'نهصد'
];
const _scales = ['', 'هزار', 'میلیون', 'میلیارد', 'تریلیون'];

String _three(int n) {
  final parts = <String>[];
  final h = n ~/ 100;
  final r = n % 100;
  if (h > 0) parts.add(_hund[h]);
  if (r > 0) {
    if (r < 20) {
      parts.add(_ones[r]);
    } else {
      final t = r ~/ 10;
      final o = r % 10;
      parts.add(o == 0 ? _tens[t] : '${_tens[t]} و ${_ones[o]}');
    }
  }
  return parts.join(' و ');
}

String numberToWords(int n) {
  if (n == 0) return 'صفر';
  if (n < 0) return 'منفی ${numberToWords(-n)}';
  final groups = <int>[];
  var x = n;
  while (x > 0) {
    groups.add(x % 1000);
    x ~/= 1000;
  }
  if (groups.length > _scales.length) return '';
  final parts = <String>[];
  for (var i = groups.length - 1; i >= 0; i--) {
    if (groups[i] == 0) continue;
    final w = _three(groups[i]);
    parts.add(i == 0 ? w : '$w ${_scales[i]}');
  }
  return parts.join(' و ');
}

// ---------------- لوگو ----------------
/// لوگو را به اندازه‌ی استاندارد (حداکثر ۴۸۰×۲۴۰ پیکسل) کوچک می‌کند و نسبت تصویر را حفظ می‌کند.
Uint8List processLogo(Uint8List bytes) {
  var im = img.decodeImage(bytes);
  if (im == null) {
    throw Exception('فایل انتخاب‌شده تصویر معتبر نیست');
  }
  im = img.bakeOrientation(im);
  const maxW = 480.0, maxH = 240.0;
  final scale = math.min(1.0, math.min(maxW / im.width, maxH / im.height));
  if (scale < 1.0) {
    im = img.copyResize(
      im,
      width: (im.width * scale).round(),
      height: (im.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodePng(im));
}
