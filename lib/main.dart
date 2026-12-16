import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';

void main() {
  runApp(const PiutangApp());
}

class PiutangApp extends StatelessWidget {
  const PiutangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'PIUTANG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      initialRoute: Routes.home,
      getPages: AppPages.pages,
    );
  }
}
