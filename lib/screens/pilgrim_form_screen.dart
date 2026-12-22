import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models/pilgrim.dart';

class PilgrimFormScreen extends StatefulWidget {
  const PilgrimFormScreen({super.key, this.pilgrim});
  final Pilgrim? pilgrim;

  @override
  State<PilgrimFormScreen> createState() => _PilgrimFormScreenState();
}

class _PilgrimFormScreenState extends State<PilgrimFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _passport;
  late final TextEditingController _nationality;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _notes;
  late final TextEditingController _birthDate;
  late final TextEditingController _travelDate;
  late final TextEditingController _passportExpiry;

  String _applicationStatus = 'جديد';
  String _fileStatus = 'نشط';
  bool _saving = false;

  bool get _editing => widget.pilgrim != null;

  @override
  void initState() {
    super.initState();
    final pilgrim = widget.pilgrim;
    _name = TextEditingController(text: pilgrim?.fullName ?? '');
    _passport = TextEditingController(text: pilgrim?.passportNumber ?? '');
    _nationality = TextEditingController(text: pilgrim?.nationality ?? '');
    _phone = TextEditingController(text: pilgrim?.phone ?? '');
    _email = TextEditingController(text: pilgrim?.email ?? '');
    _notes = TextEditingController(text: pilgrim?.notes ?? '');
    _birthDate = TextEditingController(text: pilgrim?.dateOfBirth ?? '');
    _travelDate = TextEditingController(text: pilgrim?.travelDate ?? '');
    _passportExpiry = TextEditingController(text: pilgrim?.passportExpiry ?? '');
    _applicationStatus = pilgrim?.applicationStatus ?? 'جديد';
    _fileStatus = pilgrim?.fileStatus ?? 'نشط';
  }

  @override
  void dispose() {
    _name.dispose();
    _passport.dispose();
    _nationality.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    _birthDate.dispose();
    _travelDate.dispose();
    _passportExpiry.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final existing = DateTime.tryParse(controller.text);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: existing ?? now,
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year + 20),
      helpText: 'اختر التاريخ',
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
    );
    if (picked == null || !mounted) return;
    controller.text = picked.toIso8601String().split('T').first;
  }

  Future<bool> _confirmDuplicatePassport() async {
    final duplicate = await AppDatabase.instance.hasDuplicatePassport(
      _passport.text,
      excludeId: widget.pilgrim?.id,
    );
    if (!duplicate || !mounted) return true;
    final continueSaving = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFB17A19)),
        title: const Text('رقم الجواز مسجل مسبقاً'),
        content: const Text(
          'يوجد ملف آخر يحمل رقم الجواز نفسه. راجع البيانات قبل المتابعة. هل تريد الحفظ على أي حال؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('مراجعة البيانات'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('متابعة الحفظ'),
          ),
        ],
      ),
    );
    return continueSaving ?? false;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final passportConfirmed = await _confirmDuplicatePassport();
    if (!passportConfirmed || !mounted) return;
    setState(() => _saving = true);

    final now = DateTime.now().toIso8601String();
    final existing = widget.pilgrim;
    final pilgrim = Pilgrim(
      id: existing?.id ?? '',
      fileNumber: existing?.fileNumber ?? '',
      fullName: _name.text.trim(),
      passportNumber: _passport.text.trim(),
      nationality: _nationality.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      dateOfBirth: _birthDate.text,
      travelDate: _travelDate.text,
      passportExpiry: _passportExpiry.text,
      notes: _notes.text.trim(),
      fileStatus: _fileStatus,
      applicationStatus: _applicationStatus,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    try {
      if (_editing) {
        await AppDatabase.instance.updatePilgrim(pilgrim);
      } else {
        await AppDatabase.instance.createPilgrim(pilgrim);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الملف: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? 'تعديل بيانات المعتمر' : 'إضافة معتمر جديد'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
            children: [
              _introCard(),
              const SizedBox(height: 18),
              _sectionTitle('البيانات الأساسية', Icons.person_outline_rounded),
              const SizedBox(height: 10),
              _textField(
                controller: _name,
                label: 'الاسم الكامل',
                hint: 'اكتب الاسم كما يظهر في الوثائق',
                icon: Icons.badge_outlined,
                requiredField: true,
              ),
              const SizedBox(height: 11),
              _textField(
                controller: _passport,
                label: 'رقم الجواز',
                hint: 'سيتم تشفير الرقم داخل قاعدة البيانات',
                icon: Icons.flight_takeoff_rounded,
                textDirection: TextDirection.ltr,
              ),
              const SizedBox(height: 11),
              _textField(
                controller: _nationality,
                label: 'الجنسية',
                hint: 'مثال: يمني',
                icon: Icons.public_rounded,
              ),
              const SizedBox(height: 11),
              _textField(
                controller: _phone,
                label: 'رقم الجوال',
                hint: '+967...',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
              ),
              const SizedBox(height: 18),
              _sectionTitle('البريد الإلكتروني', Icons.alternate_email_rounded),
              const SizedBox(height: 10),
              _textField(
                controller: _email,
                label: 'البريد المرتبط بالملف',
                hint: 'اتركه فارغاً لإنشاء عنوان تجريبي تلقائياً',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E8),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: const Color(0xFFF2E2BF)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF986A1E)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'العنوان التلقائي ينتهي بـ example.invalid وهو عنوان تجريبي لا يستقبل رسائل. لن يتم إنشاء بريد فعلي قبل اعتماد النطاق والموافقة على آلية الاستخدام.',
                        style: TextStyle(fontSize: 11, height: 1.5, color: Color(0xFF78551D)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _sectionTitle('التواريخ', Icons.calendar_month_rounded),
              const SizedBox(height: 10),
              _dateField('تاريخ الميلاد', _birthDate),
              const SizedBox(height: 11),
              _dateField('تاريخ السفر', _travelDate),
              const SizedBox(height: 11),
              _dateField('تاريخ انتهاء الجواز', _passportExpiry),
              const SizedBox(height: 18),
              _sectionTitle('حالة الملف والمتابعة', Icons.track_changes_rounded),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _applicationStatus,
                decoration: const InputDecoration(
                  labelText: 'حالة الطلب',
                  prefixIcon: Icon(Icons.assignment_outlined),
                ),
                items: Pilgrim.applicationStatuses
                    .map((status) => DropdownMenuItem(value: status, child: Text(status)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _applicationStatus = value);
                },
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: _fileStatus,
                decoration: const InputDecoration(
                  labelText: 'حالة الملف',
                  prefixIcon: Icon(Icons.folder_outlined),
                ),
                items: Pilgrim.fileStatuses
                    .map((status) => DropdownMenuItem(value: status, child: Text(status)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _fileStatus = value);
                },
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: _notes,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'ملاحظات الموظف',
                  hintText: 'أضف أي تفاصيل مساعدة...',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ بيانات المعتمر'),
                ),
              ),
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  'رقم الملف يُنشأ تلقائياً عند الحفظ ولا يعتمد على رقم الجواز.',
                  style: TextStyle(color: Color(0xFF8490A0), fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _introCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173657), Color(0xFF236E6A)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            height: 45,
            width: 45,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.shield_outlined, color: Color(0xFFE8C06A), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _editing
                  ? 'راجع البيانات قبل حفظ التعديلات. رقم الملف ثابت ولا يتغير.'
                  : 'أدخل بيانات تجريبية. أرقام الجواز والهاتف تُخزّن مشفّرة محلياً.',
              style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF1B6A67)),
        const SizedBox(width: 7),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ],
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool requiredField = false,
    TextInputType? keyboardType,
    TextDirection? textDirection,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: textDirection,
      textAlign: textDirection == TextDirection.ltr ? TextAlign.left : TextAlign.right,
      decoration: InputDecoration(labelText: label, hintText: hint, prefixIcon: Icon(icon)),
      validator: requiredField
          ? (value) => value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null
          : (label == 'البريد المرتبط بالملف'
              ? (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final email = value.trim();
                  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                      ? null
                      : 'أدخل بريداً إلكترونياً صحيحاً';
                }
              : null),
    );
  }

  Widget _dateField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: () => _pickDate(controller),
      decoration: InputDecoration(
        labelText: label,
        hintText: 'YYYY-MM-DD',
        prefixIcon: const Icon(Icons.event_outlined),
        suffixIcon: IconButton(
          tooltip: 'مسح التاريخ',
          onPressed: () => controller.clear(),
          icon: const Icon(Icons.close_rounded, size: 18),
        ),
      ),
    );
  }
}
