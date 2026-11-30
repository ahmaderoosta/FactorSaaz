import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class Store {
  static Future<Seller> loadSeller() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('seller');
    if (s == null) return Seller();
    try {
      return Seller.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return Seller();
    }
  }

  static Future<void> saveSeller(Seller s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('seller', jsonEncode(s.toJson()));
  }

  static Future<int> lastNo() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('last_no') ?? 0;
  }

  static Future<void> setLastNo(int n) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('last_no', n);
  }
}
