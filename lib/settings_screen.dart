import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';
import 'storage.dart';
import 'utils.dart';
import 'dart:convert';

class SettingsScreen extends StatefulWidget {
  final Seller seller;
  const SettingsScreen({super.key, required this.seller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _title, _subtitle, _phone, _address, _bank,
      _notes, _tax, _signSeller, _signBuyer;
  late String _currency;
  late String _logo;
  late bool _words;

  @override
  void initState() {
    super.initState();
    final s = widget.seller;
    _title = TextEditingController(text: s.title);
    _subtitle = TextEditingController(text: s.subtitle);
    _phone = TextEditingController(text: s.phone);
    _address = TextEditingController(text: s.address);
    _bank = TextEditingController(text: s.bankInfo);
    _notes = TextEditingController(text: s.defaultNotes);
    _tax = TextEditingController(
        text: s.defaultTax > 0 ? fmtNum(s.defaultTax) : '');
    _signSeller = TextEditingController(text: s.signSeller);
    _signBuyer = TextEditingController(text: s.signBuyer);
    _currency = s.currency;
    _logo = s.logoB64;
    _words = s.showWords;
  }

  Future<void> _pickLogo() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 1600);
      if (x == null) return;
      final raw = await x.readAsBytes();
      final out = processLogo(raw); // تغییر اندازه‌ی خودکار
      setState(() => _logo = base64Encode(out));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('خطا در انتخاب لوگو: $e')));
    }
  }

  Future<void> _save() async {
    final s = Seller(
      title: _title.text.trim(),
      subtitle: _subtitle.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      bankInfo: _bank.text.trim(),
      currency: _currency,
      defaultNotes: _notes.text.trim(),
      signSeller: _signSeller.text.trim(),
      signBuyer: _signBuyer.text.trim(),
      logoB64: _logo,
      defaultTax: parseNum(_tax.text),
      showWords: _words,
    );
    await Store.saveSeller(s);
    if (!mounted) return;
    Navigator.pop(context, s);
  }

  Widget _f(TextEditingController c, String label,
          {int lines = 1, TextInputType? type, String? hint}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          maxLines: lines,
          keyboardType: type,
          decoration: InputDecoration(labelText: label, hintText: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final logoBytes = _logo.isEmpty ? null : base64Decode(_logo);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مشخصات فروشنده / فروشگاه')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 110,
                      height: 80,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: logoBytes == null
                          ? const Center(child: Text('بدون لوگو'))
                          : Image.memory(logoBytes, fit: BoxFit.contain),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: _pickLogo,
                            icon: const Icon(Icons.image),
                            label: const Text('انتخاب لوگو'),
                          ),
                          if (_logo.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => _logo = ''),
                              child: const Text('حذف لوگو'),
                            ),
                          const Text(
                            'اندازه‌ی لوگو به‌صورت خودکار استاندارد می‌شود.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _f(_title, 'عنوان بالای فاکتور (نام فروشگاه / شرکت)',
                hint: 'مثلاً: طلافروشی بهنام'),
            _f(_subtitle, 'زیرعنوان (اختیاری)',
                hint: 'مثلاً: فروش انواع طلا و جواهر'),
            _f(_phone, 'تلفن', type: TextInputType.phone),
            _f(_address, 'نشانی', lines: 2),
            _f(_bank, 'شماره حساب / کارت (اختیاری)', lines: 2),
            const Text('واحد پول'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final c in ['ریال', 'تومان'])
                  ChoiceChip(
                    label: Text(c),
                    selected: _currency == c,
                    onSelected: (_) => setState(() => _currency = c),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _f(_tax, 'درصد مالیات پیش‌فرض (۰ = بدون مالیات)',
                type: const TextInputType.numberWithOptions(decimal: true)),
            _f(_notes, 'توضیحات پیش‌فرض پایین فاکتور', lines: 2,
                hint: 'مثلاً: کالای فروخته‌شده تا ۷ روز قابل تعویض است'),
            _f(_signSeller, 'عنوان کادر امضای سمت راست'),
            _f(_signBuyer, 'عنوان کادر امضای سمت چپ'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('نمایش «مبلغ به حروف»'),
              value: _words,
              onChanged: (v) => setState(() => _words = v),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _save,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('ذخیره'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
