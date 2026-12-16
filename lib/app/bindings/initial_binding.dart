import 'package:get/get.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/services/firestore_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<AuthService>(AuthService(), permanent: true);
    Get.put<FirestoreService>(FirestoreService(), permanent: true);
    Get.put<AuthController>(
      AuthController(Get.find<AuthService>()),
      permanent: true,
    );
  }
}
