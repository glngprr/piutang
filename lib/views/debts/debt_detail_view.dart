import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';

class DebtDetailView extends StatefulWidget {
  const DebtDetailView({super.key});

  @override
  State<DebtDetailView> createState() => _DebtDetailViewState();
}

class _DebtDetailViewState extends State<DebtDetailView> {
  final DebtController _controller = Get.find<DebtController>();
  DebtModel? _debt;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is DebtModel) {
      _debt = arg;
    }
  }

  DebtModel? get _currentDebt {
    final target = _debt;
    if (target == null) return null;
    for (final d in _controller.debts) {
      if (d.id == target.id) return d;
    }
    return target;
  }

  Future<void> _openEdit(DebtModel debt) async {
    _controller.clearError();
    final result = await Get.toNamed(Routes.debtForm, arguments: debt);
    if (result is DebtModel && mounted) {
      setState(() => _debt = result);
    }
  }

  Future<void> _confirmArchive(DebtModel debt) async {
    if (_controller.isSaving.value) return;

    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Arsipkan Transaksi Utang'),
        content: const Text(
          'Transaksi akan dipindahkan ke arsip tanpa menghapus catatan '
          'riwayat pembayarannya.',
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
    final success = await _controller.archiveDebt(debt.id);
    if (!mounted) return;

    if (success) {
      Get.back(result: true);
      Get.snackbar(
        'Berhasil',
        'Transaksi utang berhasil diarsipkan.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Gagal',
        _controller.errorMessage.value ?? 'Gagal mengarsipkan utang.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Obx(() {
      final debt = _currentDebt;
      if (debt == null) {
        return Scaffold(
          appBar: AppBar(title: const Text('Detail Utang')),
          body: const Center(child: Text('Data utang tidak ditemukan.')),
        );
      }

      final customer = _controller.findCustomer(debt.customerId);
      final customerName = _controller.findCustomerName(debt.customerId);
      final status = debt.resolveStatus();

      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail Utang'),
          actions: [
            IconButton(
              tooltip: 'Ubah',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _controller.isSaving.value ? null : () => _openEdit(debt),
            ),
            IconButton(
              tooltip: 'Arsipkan',
              icon: const Icon(Icons.archive_outlined),
              onPressed:
                  _controller.isSaving.value ? null : () => _confirmArchive(debt),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            Card(
              color: scheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Sisa Utang',
                          style: TextStyle(color: scheme.onPrimaryContainer),
                        ),
                        Chip(label: Text(status.label)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DebtController.formatRupiah(debt.remainingAmount),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: scheme.onPrimaryContainer,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total: ${DebtController.formatRupiah(debt.totalAmount)}',
                          style: TextStyle(color: scheme.onPrimaryContainer),
                        ),
                        Text(
                          'Terbayar: ${DebtController.formatRupiah(debt.paidAmount)}',
                          style: TextStyle(color: scheme.onPrimaryContainer),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Informasi Transaksi',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Divider(),
                    _InfoRow(label: 'Pelanggan', value: customerName),
                    if (customer?.phone != null)
                      _InfoRow(label: 'Telepon', value: customer!.phone!),
                    _InfoRow(label: 'Deskripsi', value: debt.description),
                    _InfoRow(
                      label: 'Tgl Transaksi',
                      value: DebtController.formatDate(debt.transactionDate),
                    ),
                    _InfoRow(
                      label: 'Jatuh Tempo',
                      value: DebtController.formatDate(debt.dueDate),
                    ),
                    _InfoRow(
                      label: 'Sinkronisasi',
                      value: debt.isPendingSync
                          ? 'Menunggu koneksi (${debt.syncStatus})'
                          : 'Tersinkronisasi (SQLite & Firestore)',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                leading: Icon(Icons.payments_outlined),
                title: Text('Riwayat Pembayaran'),
                subtitle: Text(
                  'Pencatatan cicilan dan riwayat pembayaran akan terhubung '
                  'pada tahap modul Pembayaran.',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _controller.isSaving.value
                        ? null
                        : () => _openEdit(debt),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Ubah Utang'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.errorContainer,
                      foregroundColor: scheme.onErrorContainer,
                    ),
                    onPressed: _controller.isSaving.value
                        ? null
                        : () => _confirmArchive(debt),
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Arsipkan'),
                  ),
                ),
              ],
            ),
            ],
          ),
        ),
      );
    });
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          const Text(': '),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
