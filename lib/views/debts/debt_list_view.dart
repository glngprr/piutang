import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';
import 'package:piutang/views/widgets/piutang_bottom_nav.dart';

class DebtListView extends StatefulWidget {
  const DebtListView({super.key});

  @override
  State<DebtListView> createState() => _DebtListViewState();
}

class _DebtListViewState extends State<DebtListView> {
  final DebtController _controller = Get.find<DebtController>();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.fetchDebts();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddForm() {
    _controller.clearError();
    Get.toNamed(Routes.debtForm);
  }

  void _openDetail(DebtModel debt) {
    _controller.clearError();
    Get.toNamed(Routes.debtDetail, arguments: debt);
  }

  void _openArchivedDebts() {
    _controller.clearError();
    Get.toNamed(Routes.archivedDebts);
  }

  Future<void> _syncNow() async {
    final result = await _controller.syncNow();
    if (!mounted) return;
    if (result.hasFailures) {
      Get.snackbar(
        'Sinkronisasi Tertunda',
        'Sebagian data gagal dikirim ke server. Periksa koneksi Anda.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else if (result.syncedCount > 0) {
      Get.snackbar(
        'Tersinkronisasi',
        '${result.syncedCount} perubahan lokal berhasil dikirim ke Firestore.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      Get.snackbar(
        'Sudah Sinkron',
        'Seluruh data sudah sesuai dengan server.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Utang'),
        actions: [
          Obx(() {
            final pending = _controller.pendingSyncCount.value;
            return IconButton(
              tooltip: pending > 0
                  ? 'Sinkronkan ($pending tertunda)'
                  : 'Sinkronkan Data',
              icon: Badge(
                isLabelVisible: pending > 0,
                label: Text('$pending'),
                child: _controller.isSyncing.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
              ),
              onPressed: _controller.isSyncing.value ? null : _syncNow,
            );
          }),
          IconButton(
            tooltip: 'Arsip Utang',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: _openArchivedDebts,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddForm,
        icon: const Icon(Icons.add),
        label: const Text('Catat Utang'),
      ),
      bottomNavigationBar: const PiutangBottomNav(currentIndex: 2),
      body: Column(
        children: [
          Obx(() {
            final isOffline = _controller.isOfflineMode.value;
            final pendingCount = _controller.pendingSyncCount.value;
            if (!isOffline && pendingCount == 0) {
              return const SizedBox.shrink();
            }
            return Container(
              width: double.infinity,
              color: isOffline
                  ? scheme.tertiaryContainer
                  : scheme.secondaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    isOffline ? Icons.cloud_off_outlined : Icons.cloud_upload_outlined,
                    size: 18,
                    color: isOffline
                        ? scheme.onTertiaryContainer
                        : scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isOffline
                          ? 'Mode offline aktif (data dibaca dari SQLite). '
                              '${pendingCount > 0 ? "$pendingCount perubahan menunggu sinkronisasi." : ""}'
                          : '$pendingCount perubahan lokal menunggu sinkronisasi ke Firestore.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isOffline
                            ? scheme.onTertiaryContainer
                            : scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _controller.isSyncing.value ? null : _syncNow,
                    child: const Text('Sinkronkan'),
                  ),
                ],
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: _controller.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Cari pelanggan atau deskripsi utang...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: Obx(
                      () => _controller.searchQuery.value.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              tooltip: 'Bersihkan',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                _controller.setSearchQuery('');
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Obx(() {
                  final selected = _controller.statusFilter.value;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Semua'),
                          selected: selected == null,
                          onSelected: (_) => _controller.setStatusFilter(null),
                        ),
                        const SizedBox(width: 6),
                        ...DebtStatus.values.map(
                          (status) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(status.label),
                              selected: selected == status,
                              onSelected: (_) =>
                                  _controller.setStatusFilter(status),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              final isLoading = _controller.isLoading.value;
              final error = _controller.errorMessage.value;
              final allDebts = _controller.debts;
              final visibleDebts = _controller.filteredDebts;

              if (isLoading && allDebts.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (error != null && allDebts.isEmpty) {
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
                          onPressed: _controller.fetchDebts,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (allDebts.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 56,
                          color: scheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Belum ada catatan utang',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Catat transaksi utang pelanggan pertama Anda untuk mulai memantau piutang warung.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _openAddForm,
                          icon: const Icon(Icons.add),
                          label: const Text('Catat Utang'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (visibleDebts.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Tidak ada catatan utang yang cocok dengan pencarian/filter.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: _controller.fetchDebts,
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                  itemCount: visibleDebts.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Card(
                        color: scheme.primaryContainer,
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Sisa Piutang',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    DebtController.formatRupiah(
                                      _controller.totalRemainingReceivables,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: scheme.onPrimaryContainer,
                                        ),
                                  ),
                                ],
                              ),
                              Chip(
                                label: Text(
                                  '${_controller.debtorsCount} Berutang',
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final debt = visibleDebts[index - 1];
                    final status = debt.resolveStatus();
                    final customerName =
                        _controller.findCustomerName(debt.customerId);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => _openDetail(debt),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                customerName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (debt.isPendingSync)
                              const Padding(
                                padding: EdgeInsets.only(left: 6),
                                child: Tooltip(
                                  message: 'Menunggu sinkronisasi ke Firestore',
                                  child: Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 16,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              debt.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sisa: ${DebtController.formatRupiah(debt.remainingAmount)} '
                              '• Tempo: ${DebtController.formatDate(debt.dueDate)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                        trailing: _DebtStatusChip(status: status),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _DebtStatusChip extends StatelessWidget {
  const _DebtStatusChip({required this.status});

  final DebtStatus status;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (status) {
      case DebtStatus.lunas:
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        break;
      case DebtStatus.terlambat:
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
        break;
      case DebtStatus.belumLunas:
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade800;
        break;
      case DebtStatus.belumDibayar:
        bg = Colors.orange.shade50;
        fg = Colors.orange.shade900;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
