import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/controllers/payment_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/services/payment_repository.dart';
import 'package:piutang/views/debts/payment_form_sheet.dart';

class DebtDetailView extends StatefulWidget {
  const DebtDetailView({super.key});

  @override
  State<DebtDetailView> createState() => _DebtDetailViewState();
}

class _DebtDetailViewState extends State<DebtDetailView> {
  final DebtController _controller = Get.find<DebtController>();
  PaymentController? _paymentController;
  DebtModel? _debt;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is DebtModel) {
      _debt = arg;
    }
    if (Get.isRegistered<PaymentController>()) {
      _paymentController = Get.find<PaymentController>();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentDebt;
      if (!mounted || target == null) return;
      if (_controller.customers.isEmpty) {
        _controller.fetchDebts();
      }
      _paymentController?.fetchPayments(target.id);
    });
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

  Future<void> _openPaymentSheet(DebtModel debt) async {
    final paymentCtrl = _paymentController;
    if (paymentCtrl == null || debt.isPaidOff || paymentCtrl.isSaving.value) {
      return;
    }

    final result = await Get.bottomSheet<PaymentRecordResult>(
      PaymentFormSheet(debt: debt, controller: paymentCtrl),
      backgroundColor: Theme.of(context).colorScheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );

    if (result != null && mounted) {
      setState(() => _debt = result.updatedDebt);
      final paidOff = result.updatedDebt.isPaidOff;
      final offlineNote = result.savedOffline
          ? ' Tersimpan di perangkat dan akan disinkronkan saat online.'
          : '';
      Get.snackbar(
        paidOff ? 'Utang Lunas' : 'Pembayaran Dicatat',
        paidOff
            ? 'Pembayaran ${DebtController.formatRupiah(result.payment.amount)} berhasil. Transaksi kini LUNAS.$offlineNote'
            : 'Pembayaran ${DebtController.formatRupiah(result.payment.amount)} berhasil dicatat.$offlineNote',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _sendWhatsAppReminder(
    DebtModel debt,
    String customerName,
    String? phone,
  ) async {
    final paymentCtrl = _paymentController;
    if (paymentCtrl == null) return;
    final opened = await paymentCtrl.openWhatsAppReminder(
      phone: phone,
      customerName: customerName,
      debt: debt,
    );
    if (!mounted) return;
    if (!opened) {
      Get.snackbar(
        'Gagal Membuka WhatsApp',
        'Pastikan nomor telepon valid dan aplikasi WhatsApp tersedia di perangkat.',
        snackPosition: SnackPosition.BOTTOM,
      );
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
      final progress = debt.totalAmount > 0
          ? (debt.paidAmount / debt.totalAmount).clamp(0.0, 1.0)
          : 0.0;
      final hasPhone =
          customer?.phone != null && customer!.phone!.trim().isNotEmpty;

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
                color: debt.isPaidOff
                    ? Colors.green.shade50
                    : scheme.primaryContainer,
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
                            style: TextStyle(
                              color: debt.isPaidOff
                                  ? Colors.green.shade900
                                  : scheme.onPrimaryContainer,
                            ),
                          ),
                          Chip(label: Text(status.label)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DebtController.formatRupiah(debt.remainingAmount),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: debt.isPaidOff
                                  ? Colors.green.shade900
                                  : scheme.onPrimaryContainer,
                            ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.black12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total: ${DebtController.formatRupiah(debt.totalAmount)}',
                            style: TextStyle(
                              color: debt.isPaidOff
                                  ? Colors.green.shade900
                                  : scheme.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            'Terbayar: ${DebtController.formatRupiah(debt.paidAmount)}',
                            style: TextStyle(
                              color: debt.isPaidOff
                                  ? Colors.green.shade900
                                  : scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_paymentController != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: debt.isPaidOff ||
                              _controller.isSaving.value ||
                              _paymentController!.isSaving.value
                          ? null
                          : () => _openPaymentSheet(debt),
                      icon: Icon(
                        debt.isPaidOff
                            ? Icons.check_circle_outline
                            : Icons.payments_outlined,
                      ),
                      label: Text(
                        debt.isPaidOff
                            ? 'Transaksi Sudah Lunas'
                            : 'Catat Pembayaran',
                      ),
                    ),
                    if (!debt.isPaidOff && hasPhone) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _sendWhatsAppReminder(
                          debt,
                          customerName,
                          customer.phone,
                        ),
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('Kirim Pengingat via WhatsApp'),
                      ),
                    ],
                  ],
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
                      if (hasPhone)
                        _InfoRow(label: 'Telepon', value: customer.phone!),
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
                        label: 'Pengingat',
                        value: debt.isPaidOff
                            ? 'Tidak aktif (utang sudah lunas)'
                            : 'Terjadwal untuk tanggal jatuh tempo',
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
              _PaymentHistoryCard(
                debtId: debt.id,
                paymentController: _paymentController,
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

class _PaymentHistoryCard extends StatelessWidget {
  const _PaymentHistoryCard({
    required this.debtId,
    required this.paymentController,
  });

  final String debtId;
  final PaymentController? paymentController;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ctrl = paymentController;

    if (ctrl == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.payments_outlined),
          title: Text('Riwayat Pembayaran'),
          subtitle: Text('Layanan pembayaran belum tersedia.'),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Obx(() {
          final isLoading = ctrl.isLoading.value;
          final error = ctrl.errorMessage.value;
          final items = ctrl.payments;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Riwayat Pembayaran',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (items.isNotEmpty)
                    Text(
                      '${items.length} cicilan',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const Divider(),
              if (isLoading && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (error != null && items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Text(
                        error,
                        style: TextStyle(color: scheme.error),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => ctrl.fetchPayments(debtId),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Icon(Icons.history, color: Colors.black45),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Belum ada pembayaran cicilan untuk transaksi ini.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final payment = items[index];
                    final installmentNumber = items.length - index;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: scheme.secondaryContainer,
                        child: Text(
                          '#$installmentNumber',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      title: Text(
                        DebtController.formatRupiah(payment.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Tanggal: ${DebtController.formatDate(payment.paymentDate)}',
                      ),
                      trailing: payment.isPendingSync
                          ? const Tooltip(
                              message: 'Menunggu sinkronisasi ke Firestore',
                              child: Icon(
                                Icons.cloud_upload_outlined,
                                size: 18,
                                color: Colors.orange,
                              ),
                            )
                          : const Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: Colors.green,
                            ),
                    );
                  },
                ),
            ],
          );
        }),
      ),
    );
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
