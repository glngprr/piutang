import 'package:get/get.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    final authService = Get.put<AuthService>(AuthService(), permanent: true);
    final firestoreService =
        Get.put<FirestoreService>(FirestoreService(), permanent: true);
    final databaseService =
        Get.put<DatabaseService>(DatabaseService(), permanent: true);

    final customerRepository = Get.put<CustomerRepository>(
      CustomerRepository(
        databaseService: databaseService,
        firestoreService: firestoreService,
      ),
      permanent: true,
    );

    Get.put<DebtRepository>(
      DebtRepository(
        databaseService: databaseService,
        firestoreService: firestoreService,
        customerRepository: customerRepository,
      ),
      permanent: true,
    );

    Get.put<AuthController>(
      AuthController(authService),
      permanent: true,
    );
  }
}
