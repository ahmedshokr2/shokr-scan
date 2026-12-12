import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/home.dart';
import 'storage.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ShokrScanApp(api: Api(), store: FileStore()));
}

class ShokrScanApp extends StatelessWidget {
  ShokrScanApp({super.key, required this.api, required this.store});

  final Api api;
  final Store store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shokr Scan',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomeScreen(api: api, store: store),
    );
  }
}
