import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/models/customer_model.dart';
import 'package:piutang/views/widgets/piutang_bottom_nav.dart';

class CustomerListView extends StatefulWidget {
  const CustomerListView({super.key});

  @override
  State<CustomerListView> createState() => _CustomerListViewState();
}

class _CustomerListViewState extends State<CustomerListView> {
  final CustomerController _controller = Get.find<CustomerController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.fetchCustomers();
      }
    });
  }

  void _openAddForm() {
    _controller.clearError();
    Get.toNamed(Routes.customerForm);
  }

  void _openEditForm(CustomerModel customer) {
    _controller.clearError();
    Get.toNamed(Routes.customerForm, arguments: customer);
  }

  void _openArchivedCustomers() {
    _controller.clearError();
    Get.toNamed(Routes.archivedCustomers);
  }

  Future<void> _confirmArchive(CustomerModel customer) async {
    if (_controller.isSaving.value) return;

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Arsipkan Pelanggan'),
        content: Text(
          'Pelanggan "${customer.name}" tidak akan tampil di daftar pelanggan '
          'aktif, tetapi riwayat transaksinya tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await _controller.archiveCustomer(customer.id);
    if (!mounted) return;

    if (success) {
      Get.snackbar(
        'Berhasil',
        'Pelanggan berhasil diarsipkan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal mengarsipkan pelanggan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Pelanggan'),
        actions: [
          IconButton(
            tooltip: 'Arsip Pelanggan',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: _openArchivedCustomers,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddForm,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Tambah'),
      ),
      bottomNavigationBar: const PiutangBottomNav(currentIndex: 1),
      body: Obx(() {
        final isLoading = _controller.isLoading.value;
        final isSaving = _controller.isSaving.value;
        final error = _controller.errorMessage.value;
        final customers = _controller.customers;

        if (isLoading && customers.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (error != null && customers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline, size: 48, color: scheme.error),
                  const SizedBox(height: 12),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _controller.fetchCustomers,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        if (customers.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.people_outline,
                    size: 56,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada pelanggan',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tambahkan pelanggan pertama untuk mulai mencatat piutang.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _openAddForm,
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Tambah Pelanggan'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _controller.fetchCustomers,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
            itemCount: customers.length + (error != null ? 1 : 0),
            itemBuilder: (context, index) {
              if (error != null && index == 0) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: scheme.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error,
                          style: TextStyle(color: scheme.onErrorContainer),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup',
                        icon: Icon(Icons.close, color: scheme.onErrorContainer),
                        onPressed: _controller.clearError,
                      ),
                    ],
                  ),
                );
              }

              final customerIndex = error != null ? index - 1 : index;
              final customer = customers[customerIndex];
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
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      initial,
                      style: TextStyle(color: scheme.onPrimaryContainer),
                    ),
                  ),
                  title: Text(customer.name),
                  subtitle: Text(phoneText),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Ubah',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed:
                            isSaving ? null : () => _openEditForm(customer),
                      ),
                      IconButton(
                        tooltip: 'Arsipkan',
                        icon: const Icon(Icons.archive_outlined),
                        onPressed:
                            isSaving ? null : () => _confirmArchive(customer),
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
