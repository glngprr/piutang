import 'package:get/get.dart';
import 'package:piutang/app/bindings/customer_binding.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/views/auth/login_view.dart';
import 'package:piutang/views/auth/register_view.dart';
import 'package:piutang/views/customers/archived_customer_list_view.dart';
import 'package:piutang/views/customers/customer_form_view.dart';
import 'package:piutang/views/customers/customer_list_view.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/profile/profile_view.dart';

abstract class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(name: Routes.login, page: () => const LoginView()),
    GetPage(name: Routes.register, page: () => const RegisterView()),
    GetPage(name: Routes.home, page: () => const HomeView()),
    GetPage(name: Routes.profile, page: () => const ProfileView()),
    GetPage(
      name: Routes.customers,
      page: () => const CustomerListView(),
      binding: CustomerBinding(),
    ),
    GetPage(
      name: Routes.archivedCustomers,
      page: () => const ArchivedCustomerListView(),
      binding: CustomerBinding(),
    ),
    GetPage(
      name: Routes.customerForm,
      page: () => const CustomerFormView(),
      binding: CustomerBinding(),
    ),
  ];
}
