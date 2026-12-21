import 'package:get/get.dart';
import 'package:piutang/controllers/dashboard_controller.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/notification_service.dart';
import 'package:piutang/services/payment_repository.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    // Hanya daftarkan DashboardController bila repository inti tersedia
    // agar pengujian terisolasi yang hanya mendaftarkan AuthController tetap aman.
    if (!Get.isRegistered<DebtRepository>() ||
        !Get.isRegistered<CustomerRepository>()) {
      return;
    }

    if (!Get.isRegistered<DashboardController>()) {
      Get.lazyPut<DashboardController>(
        () => DashboardController(
          debtRepository: Get.find<DebtRepository>(),
          customerRepository: Get.find<CustomerRepository>(),
          paymentRepository: Get.isRegistered<PaymentRepository>()
              ? Get.find<PaymentRepository>()
              : null,
          notificationService: Get.isRegistered<NotificationService>()
              ? Get.find<NotificationService>()
              : null,
        ),
      );
    }
  }
}
