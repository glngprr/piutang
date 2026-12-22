import 'package:get/get.dart';
import 'package:piutang/app/bindings/customer_binding.dart';
import 'package:piutang/app/bindings/dashboard_binding.dart';
import 'package:piutang/app/bindings/debt_binding.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/views/auth/login_view.dart';
import 'package:piutang/views/auth/register_view.dart';
import 'package:piutang/views/customers/archived_customer_list_view.dart';
import 'package:piutang/views/customers/customer_form_view.dart';
import 'package:piutang/views/customers/customer_list_view.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/debts/archived_debt_list_view.dart';
import 'package:piutang/views/debts/debt_detail_view.dart';
import 'package:piutang/views/debts/debt_form_view.dart';
import 'package:piutang/views/debts/debt_list_view.dart';
import 'package:piutang/views/profile/profile_view.dart';

abstract class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(name: Routes.login, page: () => const LoginView()),
    GetPage(name: Routes.register, page: () => const RegisterView()),
    GetPage(
      name: Routes.home,
      page: () => const HomeView(),
      binding: DashboardBinding(),
    ),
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
    GetPage(
      name: Routes.debts,
      page: () => const DebtListView(),
      binding: DebtBinding(),
    ),
    GetPage(
      name: Routes.archivedDebts,
      page: () => const ArchivedDebtListView(),
      binding: DebtBinding(),
    ),
    GetPage(
      name: Routes.debtForm,
      page: () => const DebtFormView(),
      binding: DebtBinding(),
    ),
    GetPage(
      name: Routes.debtDetail,
      page: () => const DebtDetailView(),
      binding: DebtBinding(),
    ),
  ];
}
