import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/models/customer_model.dart';

class ArchivedCustomerListView extends StatefulWidget {
  const ArchivedCustomerListView({super.key});

  @override
  State<ArchivedCustomerListView> createState() =>
      _ArchivedCustomerListViewState();
}

class _ArchivedCustomerListViewState extends State<ArchivedCustomerListView> {
  final CustomerController _controller = Get.find<CustomerController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.fetchArchivedCustomers();
      }
    });
  }

  Future<void> _confirmRestore(CustomerModel customer) async {
    if (_controller.isSaving.value) return;

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Pulihkan Pelanggan'),
        content: Text(
          'Pelanggan "${customer.name}" akan dikembalikan ke daftar pelanggan '
          'aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await _controller.restoreCustomer(customer.id);
    if (!mounted) return;

    if (success) {
      Get.snackbar(
        'Berhasil',
        'Pelanggan berhasil dipulihkan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal memulihkan pelanggan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _confirmDelete(CustomerModel customer) async {
    if (_controller.isSaving.value) return;

    final scheme = Theme.of(context).colorScheme;
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Hapus Permanen'),
        content: Text(
          'Pelanggan "${customer.name}" akan dihapus permanen dan tidak '
          'dapat dipulihkan lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Get.back(result: true),
            child: const Text('Hapus Permanen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await _controller.deleteCustomer(customer.id);
    if (!mounted) return;

    if (success) {
      Get.snackbar(
        'Berhasil',
        'Pelanggan berhasil dihapus permanen.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal menghapus pelanggan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Arsip Pelanggan')),
      body: Obx(() {
        final isLoading = _controller.isLoadingArchived.value;
        final isSaving = _controller.isSaving.value;
        final error = _controller.errorMessage.value;
        final archived = _controller.archivedCustomers;

        if (isLoading && archived.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (error != null && archived.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, size: 48, color: scheme.error),
                  const SizedBox(height: 12),
                  Text(error, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _controller.fetchArchivedCustomers,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        if (archived.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 56,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada pelanggan yang diarsipkan',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _controller.fetchArchivedCustomers,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: archived.length,
            itemBuilder: (context, index) {
              final customer = archived[index];
              final initial = customer.name.trim().isNotEmpty
                  ? customer.name.trim().substring(0, 1).toUpperCase()
                  : '?';
              final phoneText =
                  (customer.phone != null && customer.phone!.trim().isNotEmpty)
                  ? customer.phone!
                  : 'Tidak ada nomor telepon';

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: scheme.secondaryContainer,
                    child: Text(
                      initial,
                      style: TextStyle(color: scheme.onSecondaryContainer),
                    ),
                  ),
                  title: Text(customer.name),
                  subtitle: Text(phoneText),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        onPressed: isSaving
                            ? null
                            : () => _confirmRestore(customer),
                        icon: const Icon(Icons.restore),
                        label: const Text('Pulihkan'),
                      ),
                      IconButton(
                        tooltip: 'Hapus Permanen',
                        icon: Icon(
                          Icons.delete_forever_outlined,
                          color: isSaving ? null : scheme.error,
                        ),
                        onPressed: isSaving
                            ? null
                            : () => _confirmDelete(customer),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      }),
    );
  }
}
