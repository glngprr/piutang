import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/debt_controller.dart';
import 'package:piutang/controllers/payment_controller.dart';
import 'package:piutang/models/debt_model.dart';

/// Bottom sheet untuk mencatat pembayaran cicilan atau pelunasan utang.
class PaymentFormSheet extends StatefulWidget {
  const PaymentFormSheet({
    super.key,
    required this.debt,
    required this.controller,
  });

  final DebtModel debt;
  final PaymentController controller;

  @override
  State<PaymentFormSheet> createState() => _PaymentFormSheetState();
}

class _PaymentFormSheetState extends State<PaymentFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  late DateTime _paymentDate;

  @override
  void initState() {
    super.initState();
    _paymentDate = DateTime.now();
    widget.controller.clearError();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _paymentDate = picked);
    }
  }

  void _fillFullPayment() {
    _amountController.text = widget.debt.remainingAmount.toString();
    widget.controller.clearError();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final result = await widget.controller.recordPayment(
      debt: widget.debt,
      amountText: _amountController.text,
      paymentDate: _paymentDate,
    );
    if (!mounted) return;

    if (result != null) {
      Get.back(result: result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Catat Pembayaran',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const Icon(Icons.close),
                    onPressed: () => Get.back(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sisa Utang Saat Ini',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          DebtController.formatRupiah(
                            widget.debt.remainingAmount,
                          ),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: scheme.onPrimaryContainer,
                              ),
                        ),
                      ],
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.done_all, size: 16),
                      label: const Text('Bayar Lunas'),
                      onPressed: _fillFullPayment,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Nominal Pembayaran',
                  prefixText: 'Rp ',
                  hintText: 'Contoh: 50000',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => PaymentController.validatePaymentAmount(
                  value,
                  remainingAmount: widget.debt.remainingAmount,
                  isPaidOff: widget.debt.isPaidOff,
                ),
                onChanged: (_) => widget.controller.clearError(),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Pembayaran',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(DebtController.formatDate(_paymentDate)),
                ),
              ),
              Obx(() {
                final error = widget.controller.errorMessage.value;
                if (error == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      error,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 18),
              Obx(() {
                final isSaving = widget.controller.isSaving.value;
                return FilledButton.icon(
                  onPressed: isSaving ? null : _submit,
                  icon: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.payments_outlined),
                  label: Text(
                    isSaving ? 'Menyimpan...' : 'Simpan Pembayaran',
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
