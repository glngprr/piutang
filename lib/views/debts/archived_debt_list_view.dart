import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';

class ArchivedDebtListView extends StatefulWidget {
  const ArchivedDebtListView({super.key});

  @override
  State<ArchivedDebtListView> createState() => _ArchivedDebtListViewState();
}

class _ArchivedDebtListViewState extends State<ArchivedDebtListView> {
  final DebtController _controller = Get.find<DebtController>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.fetchArchivedDebts();
      }
    });
  }

  Future<void> _confirmRestore(DebtModel debt) async {
    if (_controller.isSaving.value) return;

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Pulihkan Transaksi Utang'),
        content: Text(
          'Transaksi "${debt.description}" akan dikembalikan ke daftar utang aktif.',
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
    final success = await _controller.restoreDebt(debt.id);
    if (!mounted) return;

    if (success) {
      Get.snackbar(
        'Berhasil',
        'Transaksi utang berhasil dipulihkan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal memulihkan utang.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _confirmDelete(DebtModel debt) async {
    if (_controller.isSaving.value) return;

    if (debt.hasPayments) {
      Get.snackbar(
        'Tidak Diizinkan',
        'Transaksi yang sudah memiliki pembayaran hanya dapat diarsipkan.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final scheme = Theme.of(context).colorScheme;
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Hapus Permanen'),
        content: Text(
          'Transaksi "${debt.description}" akan dihapus permanen dan tidak '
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
    final success = await _controller.deleteDebt(debt.id);
    if (!mounted) return;

    if (success) {
      Get.snackbar(
        'Berhasil',
        'Transaksi utang berhasil dihapus permanen.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal menghapus utang.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Arsip Utang')),
      body: Obx(() {
        final isLoading = _controller.isLoadingArchived.value;
        final isSaving = _controller.isSaving.value;
        final error = _controller.errorMessage.value;
        final list = _controller.archivedDebts;

        if (isLoading && list.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (error != null && list.isEmpty) {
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
                    onPressed: _controller.fetchArchivedDebts,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        if (list.isEmpty) {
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
                    'Tidak ada utang terarsip',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _controller.fetchArchivedDebts,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final debt = list[index];
              final customerName = _controller.findCustomerName(debt.customerId);
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('$customerName • ${debt.description}'),
                  subtitle: Text(
                    'Total: ${DebtController.formatRupiah(debt.totalAmount)} | '
                    'Terbayar: ${DebtController.formatRupiah(debt.paidAmount)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Pulihkan',
                        icon: const Icon(Icons.unarchive_outlined),
                        onPressed:
                            isSaving ? null : () => _confirmRestore(debt),
                      ),
                      IconButton(
                        tooltip: debt.hasPayments
                            ? 'Tidak dapat dihapus (ada pembayaran)'
                            : 'Hapus Permanen',
                        icon: Icon(
                          Icons.delete_forever_outlined,
                          color: debt.hasPayments ? Colors.grey : scheme.error,
                        ),
                        onPressed: isSaving ? null : () => _confirmDelete(debt),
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
