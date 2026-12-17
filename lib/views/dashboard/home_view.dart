import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';

class HomeView extends GetView<AuthController> {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PIUTANG'),
        actions: [
          IconButton(
            tooltip: 'Profil',
            icon: const Icon(Icons.person_outline),
            onPressed: () => Get.toNamed(Routes.profile),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Obx(
            () => Text(
              'Halo, ${controller.displayName}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(height: 16),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Fondasi aplikasi sudah siap: login, sesi, dan navigasi '
                'berfungsi. Halaman ini bersifat sementara dan akan '
                'digantikan oleh Dashboard.',
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Get.toNamed(Routes.debts),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Kelola Utang'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => Get.toNamed(Routes.customers),
            icon: const Icon(Icons.people_outline),
            label: const Text('Kelola Pelanggan'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Get.toNamed(Routes.profile),
            icon: const Icon(Icons.person_outline),
            label: const Text('Buka Profil'),
          ),
        ],
      ),
    );
  }
}
