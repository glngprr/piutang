/// Model data pelanggan warung sesuai rancangan entitas `Customers`.
class CustomerModel {
  const CustomerModel({
    required this.id,
    required this.userId,
    required this.name,
    this.phone,
  });

  /// Sentinel untuk membedakan parameter `phone` yang tidak diisi vs `null`.
  static const Object _unset = Object();

  final String id;
  final String userId;
  final String name;
  final String? phone;

  /// Mengonversi model menjadi map dengan nama field sesuai skema data.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'name': name,
      'phone': phone,
    };
  }

  /// Membentuk [CustomerModel] dari map.
  ///
  /// Melempar [FormatException] jika field wajib (`id`, `user_id`, `name`)
  /// hilang, kosong, atau bertipe tidak valid, atau jika `phone` bukan
  /// `String` maupun `null`.
  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    final id = _readRequiredString(map, 'id');
    final userId = _readRequiredString(map, 'user_id');
    final name = _readRequiredString(map, 'name');

    final rawPhone = map['phone'];
    if (rawPhone != null && rawPhone is! String) {
      throw const FormatException(
        'Field "phone" harus berupa String atau null.',
      );
    }

    return CustomerModel(
      id: id,
      userId: userId,
      name: name,
      phone: rawPhone as String?,
    );
  }

  static String _readRequiredString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Field "$key" wajib berupa String tidak kosong.');
    }
    return value;
  }

  /// Membuat salinan [CustomerModel] dengan properti terpilih yang diperbarui.
  ///
  /// Untuk menghapus nomor telepon, kirim `phone: null` secara eksplisit.
  CustomerModel copyWith({
    String? id,
    String? userId,
    String? name,
    Object? phone = _unset,
  }) {
    return CustomerModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      phone: identical(phone, _unset) ? this.phone : phone as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CustomerModel &&
        other.id == id &&
        other.userId == userId &&
        other.name == name &&
        other.phone == phone;
  }

  @override
  int get hashCode => Object.hash(id, userId, name, phone);

  @override
  String toString() {
    return 'CustomerModel(id: $id, userId: $userId, name: $name, phone: $phone)';
  }
}
