import 'package:get/get.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/services/customer_repository.dart';
import 'package:piutang/services/database_service.dart';
import 'package:piutang/services/debt_repository.dart';
import 'package:piutang/services/firestore_service.dart';

class DebtBinding extends Bindings {
  @override
  void dependencies() {
    final firestoreService = Get.isRegistered<FirestoreService>()
        ? Get.find<FirestoreService>()
        : Get.put<FirestoreService>(FirestoreService(), permanent: true);

    final databaseService = Get.isRegistered<DatabaseService>()
        ? Get.find<DatabaseService>()
        : Get.put<DatabaseService>(DatabaseService(), permanent: true);

    final customerRepo = Get.isRegistered<CustomerRepository>()
        ? Get.find<CustomerRepository>()
        : Get.put<CustomerRepository>(
            CustomerRepository(
              databaseService: databaseService,
              firestoreService: firestoreService,
            ),
            permanent: true,
          );

    final debtRepo = Get.isRegistered<DebtRepository>()
        ? Get.find<DebtRepository>()
        : Get.put<DebtRepository>(
            DebtRepository(
              databaseService: databaseService,
              firestoreService: firestoreService,
              customerRepository: customerRepo,
            ),
            permanent: true,
          );

    Get.lazyPut<DebtController>(
      () => DebtController(
        debtRepo,
        customerRepository: customerRepo,
        firestoreService: firestoreService,
      ),
    );
  }
}
