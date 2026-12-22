import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/views/widgets/piutang_bottom_nav.dart';

class ProfileView extends GetView<AuthController> {
  const ProfileView({super.key});

  Future<void> _confirmLogout() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Anda yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      bottomNavigationBar: const PiutangBottomNav(currentIndex: 3),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Obx(
              () => CircleAvatar(
                radius: 40,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  controller.displayName.substring(0, 1).toUpperCase(),
                  style: TextStyle(
                    fontSize: 32,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Obx(
              () => Text(
                controller.displayName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 4),
            Obx(() => Text(controller.email, textAlign: TextAlign.center)),
            const SizedBox(height: 32),
            Obx(
              () => FilledButton.icon(
                onPressed: controller.isLoading.value ? null : _confirmLogout,
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
