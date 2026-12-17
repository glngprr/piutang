import 'package:get/get.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/firestore_service.dart';

class CustomerBinding extends Bindings {
  @override
  void dependencies() {
    final repository = Get.isRegistered<CustomerRepository>()
        ? Get.find<CustomerRepository>()
        : null;

    Get.lazyPut<CustomerController>(
      () => CustomerController(
        Get.find<FirestoreService>(),
        repository: repository,
      ),
    );
  }
}
