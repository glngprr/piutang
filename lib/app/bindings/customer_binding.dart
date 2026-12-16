import 'package:get/get.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/services/firestore_service.dart';

class CustomerBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CustomerController>(
      () => CustomerController(Get.find<FirestoreService>()),
    );
  }
}
