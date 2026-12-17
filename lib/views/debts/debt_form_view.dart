import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/models/debt_model.dart';

class DebtFormView extends StatefulWidget {
  const DebtFormView({super.key});

  @override
  State<DebtFormView> createState() => _DebtFormViewState();
}

class _DebtFormViewState extends State<DebtFormView> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final DebtController _controller = Get.find<DebtController>();

  DebtModel? _editingDebt;
  String? _selectedCustomerId;
  late DateTime _transactionDate;
  late DateTime _dueDate;
  String? _dateError;

  bool get _isEditing => _editingDebt != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _transactionDate = DateTime(now.year, now.month, now.day);
    _dueDate = _transactionDate.add(const Duration(days: 7));

    final arg = Get.arguments;
    if (arg is DebtModel) {
      _editingDebt = arg;
      _selectedCustomerId = arg.customerId;
      _descriptionController.text = arg.description;
      _amountController.text = arg.totalAmount.toString();
      _transactionDate = arg.transactionDate;
      _dueDate = arg.dueDate;
    } else if (arg is String && arg.trim().isNotEmpty) {
      _selectedCustomerId = arg;
    }

    _controller.clearError();
    if (_controller.customers.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _controller.fetchDebts();
        }
      });
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickTransactionDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _transactionDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _transactionDate = picked;
      _dateError = DebtController.validateDueDate(_transactionDate, _dueDate);
    });
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate.isBefore(_transactionDate) ? _transactionDate : _dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = picked;
      _dateError = DebtController.validateDueDate(_transactionDate, _dueDate);
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final dateErr = DebtController.validateDueDate(_transactionDate, _dueDate);
    setState(() => _dateError = dateErr);

    if (!_formKey.currentState!.validate() || dateErr != null) return;
    if (_controller.isSaving.value) return;

    if (_isEditing) {
      final updated = await _controller.updateDebt(
        debtId: _editingDebt!.id,
        customerId: _selectedCustomerId!,
        description: _descriptionController.text,
        amountText: _amountController.text,
        transactionDate: _transactionDate,
        dueDate: _dueDate,
      );
      if (!mounted || updated == null) return;

      Get.back(result: updated);
      Get.snackbar(
        'Berhasil',
        _controller.isOfflineMode.value
            ? 'Perubahan disimpan ke SQLite (menunggu sinkronisasi).'
            : 'Transaksi utang berhasil diperbarui.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } else {
      final success = await _controller.addDebt(
        customerId: _selectedCustomerId ?? '',
        description: _descriptionController.text,
        amountText: _amountController.text,
        transactionDate: _transactionDate,
        dueDate: _dueDate,
      );
      if (!mounted || !success) return;

      Get.back(result: true);
      Get.snackbar(
        'Berhasil',
        _controller.isOfflineMode.value
            ? 'Utang disimpan secara lokal di SQLite (menunggu koneksi).'
            : 'Transaksi utang berhasil dicatat.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Transaksi Utang' : 'Catat Utang Baru'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Obx(() {
                      final items = <DropdownMenuItem<String>>[
                        ..._controller.customers.map(
                          (c) => DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(c.name, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ];

                      if (_selectedCustomerId != null &&
                          !_controller.customers
                              .any((c) => c.id == _selectedCustomerId)) {
                        items.add(
                          DropdownMenuItem<String>(
                            value: _selectedCustomerId,
                            child: Text(
                              _controller.findCustomerName(_selectedCustomerId!),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        );
                      }

                      return DropdownButtonFormField<String>(
                        initialValue: items.any((i) => i.value == _selectedCustomerId)
                            ? _selectedCustomerId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pelanggan',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        items: items,
                        onChanged: (value) {
                          setState(() => _selectedCustomerId = value);
                        },
                        validator: DebtController.validateCustomerId,
                      );
                    }),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi utang',
                        hintText: 'Contoh: Beras 5kg + Minyak 2L',
                        prefixIcon: Icon(Icons.description_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: DebtController.validateDescription,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Nominal utang (Rp)',
                        hintText: 'Contoh: 50000',
                        prefixIcon: Icon(Icons.payments_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: DebtController.validateTotalAmount,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickTransactionDate,
                            icon: const Icon(Icons.calendar_today_outlined, size: 18),
                            label: Text(
                              'Tgl Transaksi:\n${DebtController.formatDate(_transactionDate)}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDueDate,
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(
                              'Jatuh Tempo:\n${DebtController.formatDate(_dueDate)}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_dateError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _dateError!,
                        style: TextStyle(color: scheme.error, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Obx(() {
                      final message = _controller.errorMessage.value;
                      if (message == null) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: scheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                message,
                                style: TextStyle(
                                  color: scheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    Obx(
                      () => FilledButton(
                        onPressed:
                            _controller.isSaving.value ? null : _submit,
                        child: _controller.isSaving.value
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _isEditing
                                    ? 'Simpan Perubahan'
                                    : 'Simpan Transaksi',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
