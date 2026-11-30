import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'invoice_screen.dart';

void main() => runApp(const FaktorApp());

class FaktorApp extends StatelessWidget {
  const FaktorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'BNazanin',
      colorSchemeSeed: const Color(0xFF1B5E70),
    );
    return MaterialApp(
      title: 'فاکتورساز',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontSizeFactor: 1.12),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        ),
      ),
      home: const InvoiceScreen(),
    );
  }
}
