class Pilgrim {
  const Pilgrim({
    required this.id,
    required this.fileNumber,
    required this.fullName,
    required this.passportNumber,
    required this.nationality,
    required this.phone,
    required this.email,
    required this.dateOfBirth,
    required this.travelDate,
    required this.passportExpiry,
    required this.notes,
    required this.fileStatus,
    required this.applicationStatus,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fileNumber;
  final String fullName;
  final String passportNumber;
  final String nationality;
  final String phone;
  final String email;
  final String dateOfBirth;
  final String travelDate;
  final String passportExpiry;
  final String notes;
  final String fileStatus;
  final String applicationStatus;
  final String createdAt;
  final String updatedAt;

  Pilgrim copyWith({
    String? id,
    String? fileNumber,
    String? fullName,
    String? passportNumber,
    String? nationality,
    String? phone,
    String? email,
    String? dateOfBirth,
    String? travelDate,
    String? passportExpiry,
    String? notes,
    String? fileStatus,
    String? applicationStatus,
    String? createdAt,
    String? updatedAt,
  }) {
    return Pilgrim(
      id: id ?? this.id,
      fileNumber: fileNumber ?? this.fileNumber,
      fullName: fullName ?? this.fullName,
      passportNumber: passportNumber ?? this.passportNumber,
      nationality: nationality ?? this.nationality,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      travelDate: travelDate ?? this.travelDate,
      passportExpiry: passportExpiry ?? this.passportExpiry,
      notes: notes ?? this.notes,
      fileStatus: fileStatus ?? this.fileStatus,
      applicationStatus: applicationStatus ?? this.applicationStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static const applicationStatuses = <String>[
    'جديد',
    'بانتظار التحقق',
    'قيد المعالجة',
    'مكتمل',
    'مرفوض',
    'يحتاج إلى مراجعة',
  ];

  static const fileStatuses = <String>['نشط', 'مؤرشف', 'يحتاج مراجعة'];

  static String applicationStatusLabel(String value) => value;

  String get formattedTravelDate {
    if (travelDate.isEmpty) return 'غير محدد';
    final date = DateTime.tryParse(travelDate);
    if (date == null) return travelDate;
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  String get createdDateLabel {
    final date = DateTime.tryParse(createdAt);
    if (date == null) return '';
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }
}
