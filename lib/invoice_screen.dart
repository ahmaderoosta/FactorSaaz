import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'models.dart';
import 'pdf_builder.dart';
import 'preview_screen.dart';
import 'settings_screen.dart';
import 'storage.dart';
import 'utils.dart';

class _ItemCtl {
  final name = TextEditingController();
  final unit = TextEditingController(text: 'عدد');
  final qty = TextEditingController(text: '1');
  final price = TextEditingController();
  double get total => parseNum(qty.text) * parseNum(price.text);
  void dispose() {
    name.dispose();
    unit.dispose();
    qty.dispose();
    price.dispose();
  }
}

class InvoiceScreen extends StatefulWidget {
  const InvoiceScreen({super.key});
  @override
  State<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends State<InvoiceScreen> {
  Seller _seller = Seller();
  bool _ready = false;
  bool _busy = false;

  static const _docTypes = [
    'فاکتور فروش',
    'پیش‌فاکتور',
    'فاکتور خرید',
    'صورتحساب',
    'رسید',
  ];
  String _docType = 'فاکتور فروش';

  final _number = TextEditingController();
  final _year = TextEditingController();
  final _day = TextEditingController();
  int _month = 1;

  final _buyer = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _discount = TextEditingController();
  final _tax = TextEditingController();
  final _paid = TextEditingController();
  final _notes = TextEditingController();

  final List<_ItemCtl> _items = [_ItemCtl()];
  PaperChoice _paper = PaperChoice.auto;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final s = await Store.loadSeller();
    final last = await Store.lastNo();
    _seller = s;
    _number.text = '${last + 1}';
    _setToday();
    _tax.text = s.defaultTax > 0 ? fmtNum(s.defaultTax) : '';
    _notes.text = s.defaultNotes;
    if (!mounted) return;
    setState(() => _ready = true);
    if (s.title.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openSettings());
    }
  }

  void _setToday() {
    final j = Jalali.now();
    _year.text = '${j.year}';
    _month = j.month;
    _day.text = '${j.day}';
  }

  Future<void> _openSettings() async {
    final r = await Navigator.push<Seller>(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(seller: _seller)),
    );
    if (r != null) {
      setState(() {
        _seller = r;
        if (_tax.text.trim().isEmpty && r.defaultTax > 0) {
          _tax.text = fmtNum(r.defaultTax);
        }
        if (_notes.text.trim().isEmpty) _notes.text = r.defaultNotes;
      });
    }
  }

  String? _dateText() {
    final y = int.tryParse(toEn(_year.text.trim()));
    final d = int.tryParse(toEn(_day.text.trim()));
    if (y == null || d == null || y < 1200 || y > 1700) return null;
    try {
      final len = Jalali(y, _month, 1).monthLength;
      if (d < 1 || d > len) return null;
    } catch (_) {
      return null;
    }
    return '$y/${_month.toString().padLeft(2, '0')}/${d.toString().padLeft(2, '0')}';
  }

  InvoiceData _collect() {
    final items = <InvoiceItem>[];
    for (final c in _items) {
      final name = c.name.text.trim();
      final price = parseNum(c.price.text);
      if (name.isEmpty && price == 0) continue;
      items.add(InvoiceItem(
        name: name.isEmpty ? '-' : name,
        unit: c.unit.text.trim(),
        qty: parseNum(c.qty.text),
        price: price,
      ));
    }
    return InvoiceData(
      docType: _docType,
      number: _number.text.trim(),
      dateText: _dateText() ?? '',
      buyerName: _buyer.text.trim(),
      buyerPhone: _phone.text.trim(),
      buyerAddress: _address.text.trim(),
      notes: _notes.text.trim(),
      items: items,
      discount: parseNum(_discount.text),
      taxPercent: parseNum(_tax.text),
      paid: parseNum(_paid.text),
    );
  }

  void _msg(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m)));

  Future<void> _makePdf() async {
    if (_seller.title.isEmpty) {
      _msg('ابتدا عنوان فروشگاه / شرکت را در تنظیمات وارد کنید');
      _openSettings();
      return;
    }
    if (_dateText() == null) {
      _msg('تاریخ واردشده معتبر نیست');
      return;
    }
    final data = _collect();
    if (data.items.isEmpty) {
      _msg('حداقل یک قلم کالا وارد کنید');
      return;
    }
    setState(() => _busy = true);
    try {
      final bytes = await buildInvoicePdf(data, _seller, _paper);
      final n = int.tryParse(toEn(data.number));
      if (n != null) await Store.setLastNo(n);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PreviewScreen(
            bytes: bytes,
            fileName: 'factor-${toEn(data.number)}.pdf',
          ),
        ),
      );
    } catch (e) {
      _msg('خطا در ساخت PDF: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _newInvoice() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('فاکتور جدید'),
          content: const Text('اطلاعات این فاکتور پاک شود و فاکتور جدید شروع شود؟'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('بله')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final last = await Store.lastNo();
    setState(() {
      for (final c in _items) {
        c.dispose();
      }
      _items
        ..clear()
        ..add(_ItemCtl());
      _buyer.clear();
      _phone.clear();
      _address.clear();
      _discount.clear();
      _paid.clear();
      _number.text = '${last + 1}';
      _notes.text = _seller.defaultNotes;
      _tax.text = _seller.defaultTax > 0 ? fmtNum(_seller.defaultTax) : '';
    });
  }

  Widget _f(TextEditingController c, String label,
      {TextInputType? type, int lines = 1, String? suffix}) {
    return TextField(
      controller: c,
      keyboardType: type,
      maxLines: lines,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, suffixText: suffix),
    );
  }

  Widget _card(String title, List<Widget> children) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );

  static const _gap = SizedBox(height: 10);
  static const _numType = TextInputType.numberWithOptions(decimal: true);

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    final data = _collect();
    final cur = _seller.currency;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_seller.title.isEmpty ? 'فاکتورساز' : _seller.title),
          actions: [
            IconButton(
              tooltip: 'فاکتور جدید',
              icon: const Icon(Icons.note_add_outlined),
              onPressed: _newInvoice,
            ),
            IconButton(
              tooltip: 'تنظیمات فروشنده و لوگو',
              icon: const Icon(Icons.settings),
              onPressed: _openSettings,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _card('مشخصات فاکتور', [
              Wrap(
                spacing: 8,
                children: [
                  for (final t in _docTypes)
                    ChoiceChip(
                      label: Text(t),
                      selected: _docType == t,
                      onSelected: (_) => setState(() => _docType = t),
                    ),
                ],
              ),
              _gap,
              _f(_number, 'شماره فاکتور', type: TextInputType.number),
              _gap,
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: _f(_day, 'روز', type: TextInputType.number),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: DropdownButtonFormField<int>(
                      value: _month,
                      decoration: const InputDecoration(labelText: 'ماه'),
                      items: [
                        for (var i = 0; i < 12; i++)
                          DropdownMenuItem(value: i + 1, child: Text(kMonths[i])),
                      ],
                      onChanged: (v) => setState(() => _month = v ?? _month),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: _f(_year, 'سال', type: TextInputType.number),
                  ),
                  IconButton(
                    tooltip: 'امروز',
                    icon: const Icon(Icons.today),
                    onPressed: () => setState(_setToday),
                  ),
                ],
              ),
              if (_dateText() == null)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('تاریخ معتبر نیست',
                      style: TextStyle(color: Colors.red)),
                ),
            ]),
            _card('مشخصات خریدار', [
              _f(_buyer, 'نام خریدار'),
              _gap,
              _f(_phone, 'تلفن / موبایل', type: TextInputType.phone),
              _gap,
              _f(_address, 'نشانی (اختیاری)', lines: 2),
            ]),
            _card('اقلام فاکتور', [
              for (var i = 0; i < _items.length; i++) _itemCard(i, cur),
              OutlinedButton.icon(
                onPressed: () => setState(() => _items.add(_ItemCtl())),
                icon: const Icon(Icons.add),
                label: const Text('افزودن ردیف'),
              ),
            ]),
            _card('محاسبات', [
              _f(_discount, 'تخفیف (مبلغ)', type: _numType, suffix: cur),
              _gap,
              _f(_tax, 'مالیات (درصد)', type: _numType, suffix: '٪'),
              _gap,
              _f(_paid, 'مبلغ پرداخت‌شده / بیعانه', type: _numType, suffix: cur),
              const Divider(height: 24),
              _sumRow('جمع اقلام', data.subtotal, cur),
              if (data.discount > 0) _sumRow('تخفیف', data.discount, cur),
              if (data.taxPercent > 0) _sumRow('مالیات', data.taxAmount, cur),
              _sumRow('جمع کل فاکتور', data.grand, cur, big: true),
              if (data.paid > 0) _sumRow('مانده حساب', data.remaining, cur),
            ]),
            _card('توضیحات و کاغذ', [
              _f(_notes, 'توضیحات پایین فاکتور', lines: 2),
              _gap,
              const Text('اندازه کاغذ'),
              const SizedBox(height: 6),
              SegmentedButton<PaperChoice>(
                segments: const [
                  ButtonSegment(value: PaperChoice.auto, label: Text('خودکار')),
                  ButtonSegment(value: PaperChoice.a5, label: Text('A5')),
                  ButtonSegment(value: PaperChoice.a4, label: Text('A4')),
                ],
                selected: {_paper},
                onSelectionChanged: (s) => setState(() => _paper = s.first),
              ),
              const SizedBox(height: 6),
              const Text(
                'خودکار: اگر اقلام در یک برگ A5 جا شوند A5، وگرنه A4 (و در صورت نیاز چندبرگی).',
                style: TextStyle(fontSize: 12),
              ),
            ]),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: _busy ? null : _makePdf,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('ساخت PDF و چاپ', style: TextStyle(fontSize: 18)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _sumRow(String label, double v, String cur, {bool big = false}) {
    final st = TextStyle(
      fontSize: big ? 20 : 15,
      fontWeight: big ? FontWeight.bold : FontWeight.normal,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(label, style: st),
          const Spacer(),
          Text('${toFa(fmtNum(v))} $cur', style: st),
        ],
      ),
    );
  }

  Widget _itemCard(int i, String cur) {
    final c = _items[i];
    return Container(
      key: ObjectKey(c),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(radius: 12, child: Text(toFa('${i + 1}'))),
              const SizedBox(width: 8),
              Expanded(child: _f(c.name, 'شرح کالا / خدمات')),
              IconButton(
                tooltip: 'حذف ردیف',
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => setState(() {
                  if (_items.length == 1) {
                    c.name.clear();
                    c.price.clear();
                    c.qty.text = '1';
                  } else {
                    _items.removeAt(i).dispose();
                  }
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(flex: 2, child: _f(c.qty, 'تعداد', type: _numType)),
              const SizedBox(width: 6),
              Expanded(flex: 2, child: _f(c.unit, 'واحد')),
              const SizedBox(width: 6),
              Expanded(flex: 4, child: _f(c.price, 'فی (قیمت واحد)', type: _numType)),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'مبلغ: ${toFa(fmtNum(c.total))} $cur',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
