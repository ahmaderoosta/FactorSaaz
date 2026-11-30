import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

enum PaperChoice { auto, a5, a4 }

/// مشخصات فروشنده / فروشگاه که یک بار تنظیم می‌شود و ذخیره می‌ماند.
class Seller {
  String title;
  String subtitle;
  String phone;
  String address;
  String bankInfo;
  String currency;
  String defaultNotes;
  String signSeller;
  String signBuyer;
  String logoB64;
  double defaultTax;
  bool showWords;

  Seller({
    this.title = '',
    this.subtitle = '',
    this.phone = '',
    this.address = '',
    this.bankInfo = '',
    this.currency = 'ریال',
    this.defaultNotes = '',
    this.signSeller = 'مهر و امضای فروشنده',
    this.signBuyer = 'امضای خریدار',
    this.logoB64 = '',
    this.defaultTax = 0,
    this.showWords = true,
  });

  Uint8List? get logoBytes =>
      logoB64.isEmpty ? null : Uint8List.fromList(base64Decode(logoB64));

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'phone': phone,
        'address': address,
        'bankInfo': bankInfo,
        'currency': currency,
        'defaultNotes': defaultNotes,
        'signSeller': signSeller,
        'signBuyer': signBuyer,
        'logoB64': logoB64,
        'defaultTax': defaultTax,
        'showWords': showWords,
      };

  factory Seller.fromJson(Map<String, dynamic> j) {
    final d = Seller();
    return Seller(
      title: j['title'] ?? d.title,
      subtitle: j['subtitle'] ?? d.subtitle,
      phone: j['phone'] ?? d.phone,
      address: j['address'] ?? d.address,
      bankInfo: j['bankInfo'] ?? d.bankInfo,
      currency: j['currency'] ?? d.currency,
      defaultNotes: j['defaultNotes'] ?? d.defaultNotes,
      signSeller: j['signSeller'] ?? d.signSeller,
      signBuyer: j['signBuyer'] ?? d.signBuyer,
      logoB64: j['logoB64'] ?? d.logoB64,
      defaultTax: (j['defaultTax'] ?? 0).toDouble(),
      showWords: j['showWords'] ?? true,
    );
  }
}

class InvoiceItem {
  String name;
  String unit;
  double qty;
  double price;
  InvoiceItem({
    required this.name,
    this.unit = '',
    required this.qty,
    required this.price,
  });
  double get total => qty * price;
}

class InvoiceData {
  String docType;
  String number;
  String dateText;
  String buyerName;
  String buyerPhone;
  String buyerAddress;
  String notes;
  List<InvoiceItem> items;
  double discount;
  double taxPercent;
  double paid;

  InvoiceData({
    required this.docType,
    required this.number,
    required this.dateText,
    this.buyerName = '',
    this.buyerPhone = '',
    this.buyerAddress = '',
    this.notes = '',
    required this.items,
    this.discount = 0,
    this.taxPercent = 0,
    this.paid = 0,
  });

  double get subtotal => items.fold(0.0, (s, e) => s + e.total);
  double get afterDiscount => math.max(0, subtotal - discount);
  double get taxAmount => afterDiscount * taxPercent / 100;
  double get grand => afterDiscount + taxAmount;
  double get remaining => grand - paid;
}
