import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/bindings/initial_binding.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/firebase_options.dart';
import 'package:piutang/services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Pulihkan status login sebelum aplikasi digambar.
  final hasSession = await AuthService().hasActiveSession();

  runApp(PiutangApp(initialRoute: hasSession ? Routes.home : Routes.login));
}

class PiutangApp extends StatelessWidget {
  const PiutangApp({super.key, required this.initialRoute});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'PIUTANG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      initialBinding: InitialBinding(),
      initialRoute: initialRoute,
      getPages: AppPages.pages,
    );
  }
}
