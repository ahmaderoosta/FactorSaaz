import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'models.dart';
import 'utils.dart';

/// مشخصات چیدمان هر اندازه‌ی کاغذ (همه‌ی ابعاد به پوینت)
class _Spec {
  final PdfPageFormat fmt;
  final double margin, fs, titleFs;
  final double rowBase, lineH, nameChars, noteChars;
  final double headFirst, headCont, tableHead, footer;
  final double totalsW, sigH, logoW, logoH, metaW;
  const _Spec({
    required this.fmt,
    required this.margin,
    required this.fs,
    required this.titleFs,
    required this.rowBase,
    required this.lineH,
    required this.nameChars,
    required this.noteChars,
    required this.headFirst,
    required this.headCont,
    required this.tableHead,
    required this.footer,
    required this.totalsW,
    required this.sigH,
    required this.logoW,
    required this.logoH,
    required this.metaW,
  });
}

final _specA5 = _Spec(
  fmt: PdfPageFormat.a5,
  margin: 22,
  fs: 9.5,
  titleFs: 15,
  rowBase: 20,
  lineH: 11,
  nameChars: 24,
  noteChars: 38,
  headFirst: 165,
  headCont: 62,
  tableHead: 21,
  footer: 20,
  totalsW: 150,
  sigH: 50,
  logoW: 62,
  logoH: 56,
  metaW: 100,
);

final _specA4 = _Spec(
  fmt: PdfPageFormat.a4,
  margin: 32,
  fs: 11,
  titleFs: 20,
  rowBase: 24,
  lineH: 13,
  nameChars: 30,
  noteChars: 50,
  headFirst: 205,
  headCont: 74,
  tableHead: 25,
  footer: 22,
  totalsW: 200,
  sigH: 70,
  logoW: 84,
  logoH: 74,
  metaW: 130,
);

int _lines(String s, double chars) {
  if (s.trim().isEmpty) return 0;
  var n = 0;
  for (final p in s.split('\n')) {
    n += math.max(1, (p.length / chars).ceil());
  }
  return n;
}

double _rowH(InvoiceItem it, _Spec sp) {
  final l = math.max(1, _lines(it.name, sp.nameChars));
  return sp.rowBase + (l - 1) * sp.lineH;
}

String _wordsLine(InvoiceData inv, Seller s) {
  final w = numberToWords(inv.grand.round());
  return 'مبلغ به حروف: $w ${s.currency}';
}

List<String> _noteTexts(InvoiceData inv, Seller s) {
  final out = <String>[];
  if (s.showWords) out.add(_wordsLine(inv, s));
  if (s.bankInfo.trim().isNotEmpty) out.add('اطلاعات پرداخت: ${s.bankInfo.trim()}');
  if (inv.notes.trim().isNotEmpty) out.add('توضیحات: ${inv.notes.trim()}');
  return out;
}

List<List<String>> _totalRows(InvoiceData inv, Seller s) {
  final c = s.currency;
  final rows = <List<String>>[
    ['جمع اقلام', '${fmtNum(inv.subtotal)} $c'],
  ];
  if (inv.discount > 0) rows.add(['تخفیف', '${fmtNum(inv.discount)} $c']);
  if (inv.taxPercent > 0) {
    rows.add(['مالیات (${fmtNum(inv.taxPercent)}٪)', '${fmtNum(inv.taxAmount)} $c']);
  }
  rows.add(['جمع کل فاکتور', '${fmtNum(inv.grand)} $c']);
  if (inv.paid > 0) {
    rows.add(['مبلغ پرداخت‌شده', '${fmtNum(inv.paid)} $c']);
    rows.add(['مانده حساب', '${fmtNum(inv.remaining)} $c']);
  }
  return rows;
}

double _lastExtra(InvoiceData inv, Seller s, _Spec sp) {
  final totalsH = _totalRows(inv, s).length * (sp.lineH + 7) + 8;
  var rightH = 0.0;
  for (final t in _noteTexts(inv, s)) {
    rightH += _lines(t, sp.noteChars) * sp.lineH + 6;
  }
  return math.max(totalsH, rightH) + 10 + sp.sigH + 10;
}

List<List<InvoiceItem>> _paginate(InvoiceData inv, Seller s, _Spec sp) {
  final usable = (sp.fmt.height - 2 * sp.margin) * 0.94;
  final extra = _lastExtra(inv, s, sp);
  final pages = <List<InvoiceItem>>[[]];
  var used = sp.headFirst + sp.tableHead + sp.footer;
  for (final it in inv.items) {
    final h = _rowH(it, sp);
    if (used + h > usable && pages.last.isNotEmpty) {
      pages.add([]);
      used = sp.headCont + sp.tableHead + sp.footer;
    }
    pages.last.add(it);
    used += h;
  }
  if (used + extra > usable) {
    if (pages.last.length > 1) {
      final moved = pages.last.removeLast();
      pages.add([moved]);
    } else {
      pages.add([]);
    }
  }
  return pages;
}

const _border = PdfColors.grey700;
const _flex = [9, 46, 11, 10, 20, 24]; // ردیف، شرح، تعداد، واحد، فی، مبلغ

pw.Widget _t(
  String s,
  double size, {
  bool bold = false,
  pw.TextAlign align = pw.TextAlign.right,
  int? maxLines,
  PdfColor? color,
}) =>
    pw.Text(
      toFa(s),
      textDirection: pw.TextDirection.rtl,
      textAlign: align,
      maxLines: maxLines,
      style: pw.TextStyle(
        fontSize: size,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color,
      ),
    );

pw.Widget _cell(
  String s,
  int flex,
  double h,
  double fs, {
  bool bold = false,
  bool right = false,
  PdfColor? bg,
}) =>
    pw.Expanded(
      flex: flex,
      child: pw.Container(
        height: h,
        alignment: right ? pw.Alignment.centerRight : pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(horizontal: 4),
        decoration: pw.BoxDecoration(
          color: bg,
          border: pw.Border.all(width: 0.5, color: _border),
        ),
        child: _t(s, fs,
            bold: bold,
            align: right ? pw.TextAlign.right : pw.TextAlign.center),
      ),
    );

pw.Widget _row(List<pw.Widget> cells) =>
    pw.Row(textDirection: pw.TextDirection.rtl, children: cells);

pw.Widget _tableHeader(_Spec sp) {
  const h = ['ردیف', 'شرح کالا / خدمات', 'تعداد', 'واحد', 'فی', 'مبلغ کل'];
  return _row([
    for (var i = 0; i < h.length; i++)
      _cell(h[i], _flex[i], sp.tableHead, sp.fs,
          bold: true, bg: PdfColors.grey300),
  ]);
}

pw.Widget _itemRow(int no, InvoiceItem it, _Spec sp) {
  final h = _rowH(it, sp);
  return _row([
    _cell('$no', _flex[0], h, sp.fs),
    _cell(it.name, _flex[1], h, sp.fs, right: true),
    _cell(fmtNum(it.qty), _flex[2], h, sp.fs),
    _cell(it.unit, _flex[3], h, sp.fs),
    _cell(fmtNum(it.price), _flex[4], h, sp.fs),
    _cell(fmtNum(it.total), _flex[5], h, sp.fs, bold: true),
  ]);
}

pw.Widget _firstHeader(
    InvoiceData inv, Seller s, _Spec sp, pw.MemoryImage? logo) {
  final contact = [
    if (s.phone.trim().isNotEmpty) 'تلفن: ${s.phone.trim()}',
    if (s.address.trim().isNotEmpty) 'نشانی: ${s.address.trim()}',
  ].join('   |   ');

  final top = pw.Row(
    textDirection: pw.TextDirection.rtl,
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.SizedBox(
        width: sp.logoW,
        height: sp.logoH,
        child: logo == null
            ? pw.SizedBox()
            : pw.Image(logo, fit: pw.BoxFit.contain),
      ),
      pw.Expanded(
        child: pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              _t(s.title, sp.titleFs,
                  bold: true, align: pw.TextAlign.center, maxLines: 2),
              if (s.subtitle.trim().isNotEmpty)
                _t(s.subtitle, sp.fs,
                    align: pw.TextAlign.center, maxLines: 2),
              if (contact.isNotEmpty)
                _t(contact, sp.fs - 1,
                    align: pw.TextAlign.center, maxLines: 2),
            ],
          ),
        ),
      ),
      pw.Container(
        width: sp.metaW,
        padding: const pw.EdgeInsets.all(4),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(width: 0.6, color: _border),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _t('شماره: ${inv.number}', sp.fs, bold: true),
            pw.SizedBox(height: 3),
            _t('تاریخ: ${inv.dateText}', sp.fs, bold: true),
          ],
        ),
      ),
    ],
  );

  final buyer = pw.Container(
    padding: const pw.EdgeInsets.all(5),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(width: 0.6, color: _border),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          textDirection: pw.TextDirection.rtl,
          children: [
            pw.Expanded(
              flex: 3,
              child: _t('نام خریدار: ${inv.buyerName}', sp.fs, maxLines: 1),
            ),
            pw.Expanded(
              flex: 2,
              child: _t('تلفن: ${inv.buyerPhone}', sp.fs, maxLines: 1),
            ),
          ],
        ),
        if (inv.buyerAddress.trim().isNotEmpty) ...[
          pw.SizedBox(height: 3),
          _t('نشانی: ${inv.buyerAddress.trim()}', sp.fs, maxLines: 2),
        ],
      ],
    ),
  );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      top,
      pw.SizedBox(height: 6),
      pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey200,
          border: pw.Border.all(width: 0.6, color: _border),
        ),
        child: _t(inv.docType, sp.fs + 3,
            bold: true, align: pw.TextAlign.center),
      ),
      pw.SizedBox(height: 4),
      buyer,
      pw.SizedBox(height: 6),
    ],
  );
}

pw.Widget _contHeader(
    InvoiceData inv, Seller s, _Spec sp, int page, int total) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        textDirection: pw.TextDirection.rtl,
        children: [
          pw.Expanded(
            child: _t(s.title, sp.titleFs - 3, bold: true, maxLines: 1),
          ),
          _t('تاریخ: ${inv.dateText}', sp.fs),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey200,
          border: pw.Border.all(width: 0.6, color: _border),
        ),
        child: _t(
          'ادامه ${inv.docType} شماره ${inv.number} — برگ $page از $total',
          sp.fs + 1,
          bold: true,
          align: pw.TextAlign.center,
        ),
      ),
      pw.SizedBox(height: 6),
    ],
  );
}

pw.Widget _bottom(InvoiceData inv, Seller s, _Spec sp) {
  final rows = _totalRows(inv, s);
  final notes = _noteTexts(inv, s);

  final totals = pw.Container(
    width: sp.totalsW,
    decoration: pw.BoxDecoration(
      border: pw.Border.all(width: 0.6, color: _border),
    ),
    child: pw.Column(
      children: [
        for (final r in rows)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            color: r[0] == 'جمع کل فاکتور' ? PdfColors.grey300 : null,
            child: pw.Row(
              textDirection: pw.TextDirection.rtl,
              children: [
                _t(r[0], sp.fs, bold: r[0] == 'جمع کل فاکتور'),
                pw.Spacer(),
                _t(r[1], sp.fs, bold: true, align: pw.TextAlign.left),
              ],
            ),
          ),
      ],
    ),
  );

  final right = pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final t in notes)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: _t(t, sp.fs),
          ),
      ],
    ),
  );

  pw.Widget sig(String label) => pw.Expanded(
        child: pw.Container(
          height: sp.sigH,
          alignment: pw.Alignment.topCenter,
          padding: const pw.EdgeInsets.only(top: 4),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(width: 0.6, color: _border),
          ),
          child: _t(label, sp.fs, bold: true, align: pw.TextAlign.center),
        ),
      );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        textDirection: pw.TextDirection.rtl,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [right, pw.SizedBox(width: 10), totals],
      ),
      pw.SizedBox(height: 10),
      pw.Row(
        textDirection: pw.TextDirection.rtl,
        children: [sig(s.signSeller), pw.SizedBox(width: 10), sig(s.signBuyer)],
      ),
      pw.SizedBox(height: 4),
    ],
  );
}

/// ساخت PDF فاکتور.
/// - حالت خودکار: اگر اقلام در یک برگ A5 جا شوند A5، وگرنه A4 (چندبرگی در صورت نیاز).
Future<Uint8List> buildInvoicePdf(
  InvoiceData inv,
  Seller seller,
  PaperChoice choice,
) async {
  final regular =
      pw.Font.ttf(await rootBundle.load('assets/fonts/BNazanin.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/fonts/BNazanin-Bold.ttf'));
  final theme = pw.ThemeData.withFont(base: regular, bold: bold);

  late _Spec sp;
  late List<List<InvoiceItem>> pages;
  switch (choice) {
    case PaperChoice.a5:
      sp = _specA5;
      pages = _paginate(inv, seller, sp);
      break;
    case PaperChoice.a4:
      sp = _specA4;
      pages = _paginate(inv, seller, sp);
      break;
    case PaperChoice.auto:
      final p5 = _paginate(inv, seller, _specA5);
      if (p5.length == 1) {
        sp = _specA5;
        pages = p5;
      } else {
        sp = _specA4;
        pages = _paginate(inv, seller, sp);
      }
      break;
  }

  final logoBytes = seller.logoBytes;
  final logo = logoBytes == null ? null : pw.MemoryImage(logoBytes);

  final doc = pw.Document(
    title: '${inv.docType} ${inv.number}',
    author: seller.title,
  );

  var counter = 0;
  for (var p = 0; p < pages.length; p++) {
    final items = pages[p];
    final startNo = counter;
    counter += items.length;
    final isFirst = p == 0;
    final isLast = p == pages.length - 1;

    doc.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: sp.fmt,
          margin: pw.EdgeInsets.all(sp.margin),
          textDirection: pw.TextDirection.rtl,
          theme: theme,
        ),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            isFirst
                ? _firstHeader(inv, seller, sp, logo)
                : _contHeader(inv, seller, sp, p + 1, pages.length),
            _tableHeader(sp),
            for (var i = 0; i < items.length; i++)
              _itemRow(startNo + i + 1, items[i], sp),
            pw.Spacer(),
            if (isLast) _bottom(inv, seller, sp),
            if (pages.length > 1)
              pw.Container(
                alignment: pw.Alignment.center,
                child: _t(
                  isLast
                      ? 'برگ ${p + 1} از ${pages.length}'
                      : 'برگ ${p + 1} از ${pages.length} — ادامه در برگ بعد',
                  sp.fs - 1,
                  align: pw.TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}
