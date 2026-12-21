import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/controllers/dashboard_controller.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final AuthController _authController = Get.find<AuthController>();
  DashboardController? _dashboardController;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<DashboardController>()) {
      _dashboardController = Get.find<DashboardController>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _dashboardController?.loadDashboard();
        }
      });
    }
  }

  Future<void> _openRouteAndRefresh(String route, {dynamic arguments}) async {
    await Get.toNamed(route, arguments: arguments);
    if (mounted) {
      await _dashboardController?.loadDashboard();
    }
  }

  Future<void> _syncNow() async {
    final dashboard = _dashboardController;
    if (dashboard == null) return;
    final result = await dashboard.syncNow();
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

  Future<void> _testNotification() async {
    final dashboard = _dashboardController;
    if (dashboard == null) return;
    final granted = await dashboard.testDueReminderNotification();
    if (!mounted) return;
    Get.snackbar(
      granted ? 'Notifikasi Terkirim' : 'Izin Notifikasi Diperlukan',
      granted
          ? 'Notifikasi pengingat jatuh tempo uji telah dikirim.'
          : 'Aktifkan izin notifikasi di pengaturan perangkat Android.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  void _onBottomNavTap(int index) {
    switch (index) {
      case 0:
        _dashboardController?.loadDashboard();
        break;
      case 1:
        _openRouteAndRefresh(Routes.customers);
        break;
      case 2:
        _openRouteAndRefresh(Routes.debts);
        break;
      case 3:
        _openRouteAndRefresh(Routes.profile);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dashboard = _dashboardController;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PIUTANG'),
        actions: [
          if (dashboard != null)
            Obx(() {
              final pending = dashboard.pendingSyncCount.value;
              return IconButton(
                tooltip: pending > 0
                    ? 'Sinkronkan ($pending tertunda)'
                    : 'Sinkronkan Data',
                icon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: dashboard.isSyncing.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                ),
                onPressed: dashboard.isSyncing.value ? null : _syncNow,
              );
            }),
          IconButton(
            tooltip: 'Profil',
            icon: const Icon(Icons.person_outline),
            onPressed: () => _openRouteAndRefresh(Routes.profile),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: _onBottomNavTap,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Pelanggan',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Utang',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await dashboard?.loadDashboard();
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Obx(
              () => Text(
                'Halo, ${_authController.displayName}',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Ringkasan piutang warung hari ini',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.black54,
                  ),
            ),
            const SizedBox(height: 12),
            if (dashboard != null) ...[
              Obx(() {
                final isOffline = dashboard.isOfflineMode.value;
                final pendingCount = dashboard.pendingSyncCount.value;
                if (!isOffline && pendingCount == 0) {
                  return const SizedBox.shrink();
                }
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isOffline
                        ? scheme.tertiaryContainer
                        : scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isOffline
                            ? Icons.cloud_off_outlined
                            : Icons.cloud_upload_outlined,
                        size: 18,
                        color: isOffline
                            ? scheme.onTertiaryContainer
                            : scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isOffline
                              ? 'Mode offline aktif (data lokal SQLite).'
                                  '${pendingCount > 0 ? " $pendingCount perubahan tertunda." : ""}'
                              : '$pendingCount perubahan lokal menunggu sinkronisasi.',
                          style: TextStyle(
                            fontSize: 12,
                            color: isOffline
                                ? scheme.onTertiaryContainer
                                : scheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: dashboard.isSyncing.value ? null : _syncNow,
                        child: const Text('Sinkronkan'),
                      ),
                    ],
                  ),
                );
              }),
              Obx(() => _buildSummarySection(context, dashboard)),
            ] else
              _buildFallbackSummaryCard(context),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _openRouteAndRefresh(Routes.debts),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Kelola Utang'),
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: () => _openRouteAndRefresh(Routes.customers),
              icon: const Icon(Icons.people_outline),
              label: const Text('Kelola Pelanggan'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _openRouteAndRefresh(Routes.profile),
              icon: const Icon(Icons.person_outline),
              label: const Text('Buka Profil'),
            ),
            if (dashboard != null) ...[
              const SizedBox(height: 16),
              Obx(() => _buildReminderSection(context, dashboard)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackSummaryCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total Sisa Piutang',
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
            const SizedBox(height: 4),
            Text(
              DebtController.formatRupiah(0),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: scheme.onPrimaryContainer,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              '0 Pelanggan Berutang',
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummarySection(
    BuildContext context,
    DashboardController dashboard,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isLoading = dashboard.isLoading.value;
    final error = dashboard.errorMessage.value;

    if (isLoading && dashboard.debts.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (error != null && dashboard.debts.isEmpty) {
      return Card(
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.error_outline, color: scheme.onErrorContainer),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: dashboard.loadDashboard,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final overdueCount = dashboard.overdueDebts.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Sisa Piutang',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  DebtController.formatRupiah(
                    dashboard.totalRemainingReceivables,
                  ),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        label: 'Pelanggan Berutang',
                        value: '${dashboard.debtorsCount} Pelanggan',
                        icon: Icons.people_alt_outlined,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'Utang Belum Lunas',
                        value: '${dashboard.unpaidDebtsCount} Transaksi',
                        icon: Icons.receipt_long_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        label: 'Terlambat',
                        value: '$overdueCount Transaksi',
                        icon: Icons.warning_amber_rounded,
                        highlightError: overdueCount > 0,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        label: 'Sudah Lunas',
                        value: '${dashboard.paidOffDebtsCount} Transaksi',
                        icon: Icons.check_circle_outline,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReminderSection(
    BuildContext context,
    DashboardController dashboard,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final urgent = dashboard.urgentDebts;
    final scheduledCount = dashboard.scheduledReminderCount.value;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengingat Jatuh Tempo',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '$scheduledCount pengingat terjadwal untuk utang aktif',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: _testNotification,
                  icon: const Icon(Icons.notifications_outlined, size: 18),
                  label: const Text('Uji Notifikasi'),
                ),
              ],
            ),
            const Divider(),
            if (urgent.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Tidak ada utang yang terlambat atau jatuh tempo dalam 7 hari ke depan.',
                  style: TextStyle(color: Colors.black54),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: urgent.length > 5 ? 5 : urgent.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final debt = urgent[index];
                  final isOverdue = debt.isOverdue();
                  final customerName =
                      dashboard.findCustomerName(debt.customerId);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => _openRouteAndRefresh(
                      Routes.debtDetail,
                      arguments: debt,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: isOverdue
                          ? Colors.red.shade50
                          : Colors.orange.shade50,
                      child: Icon(
                        isOverdue
                            ? Icons.warning_amber_rounded
                            : Icons.schedule_outlined,
                        color: isOverdue
                            ? Colors.red.shade700
                            : Colors.orange.shade800,
                      ),
                    ),
                    title: Text(
                      customerName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${debt.description}\n'
                      'Sisa ${DebtController.formatRupiah(debt.remainingAmount)} • '
                      'Tempo ${DebtController.formatDate(debt.dueDate)}',
                    ),
                    isThreeLine: true,
                    trailing: Chip(
                      label: Text(
                        isOverdue ? DebtStatus.terlambat.label : 'Segera Tempo',
                        style: TextStyle(
                          fontSize: 11,
                          color: isOverdue
                              ? Colors.red.shade900
                              : Colors.orange.shade900,
                        ),
                      ),
                      backgroundColor: isOverdue
                          ? Colors.red.shade50
                          : Colors.orange.shade50,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    this.highlightError = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool highlightError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highlightError
        ? scheme.errorContainer
        : scheme.surface.withValues(alpha: 0.8);
    final fg = highlightError ? scheme.onErrorContainer : scheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: fg.withValues(alpha: 0.75),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
