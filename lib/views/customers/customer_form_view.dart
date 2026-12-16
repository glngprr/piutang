import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/models/customer_model.dart';

class CustomerFormView extends StatefulWidget {
  const CustomerFormView({super.key});

  @override
  State<CustomerFormView> createState() => _CustomerFormViewState();
}

class _CustomerFormViewState extends State<CustomerFormView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final CustomerController _controller = Get.find<CustomerController>();

  CustomerModel? _editingCustomer;

  bool get _isEditing => _editingCustomer != null;

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    if (arg is CustomerModel) {
      _editingCustomer = arg;
      _nameController.text = arg.name;
      _phoneController.text = arg.phone ?? '';
    }
    _controller.clearError();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_controller.isSaving.value) return;

    final bool success;
    if (_isEditing) {
      success = await _controller.updateCustomer(
        customerId: _editingCustomer!.id,
        name: _nameController.text,
        phone: _phoneController.text,
      );
    } else {
      success = await _controller.addCustomer(
        name: _nameController.text,
        phone: _phoneController.text,
      );
    }

    if (!mounted || !success) return;

    Get.back(result: true);
    Get.snackbar(
      'Berhasil',
      _isEditing
          ? 'Data pelanggan berhasil diperbarui.'
          : 'Pelanggan berhasil ditambahkan.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Pelanggan' : 'Tambah Pelanggan'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nama pelanggan',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: CustomerController.validateName,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Nomor telepon (opsional)',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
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
                                _isEditing ? 'Simpan Perubahan' : 'Simpan',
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
