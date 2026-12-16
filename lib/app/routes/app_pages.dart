import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/views/dashboard/home_view.dart';

abstract class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(name: Routes.home, page: () => const HomeView()),
  ];
}
