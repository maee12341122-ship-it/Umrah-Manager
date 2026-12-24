import 'package:flutter/material.dart';

import '../data/app_database.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  List<Map<String, Object?>> _audit = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final values = await AppDatabase.instance.getCompanySettings();
      final audit = await AppDatabase.instance.getAuditLogs(limit: 100);
      if (!mounted) return;
      _name.text = values['company_name'] ?? '';
      _email.text = values['company_email'] ?? '';
      _phone.text = values['company_phone'] ?? '';
      setState(() {
        _audit = audit;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('تعذر تحميل الإعدادات: $error');
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await AppDatabase.instance.saveCompanySettings(
        name: _name.text,
        email: _email.text,
        phone: _phone.text,
      );
      await _load();
      if (!mounted) return;
      setState(() => _saving = false);
      _message('تم حفظ بيانات المنشأة على هذا الجهاز');
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('تعذر الحفظ: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('إعدادات النظام')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  _sectionTitle('بيانات المنشأة', Icons.business_outlined),
                  const SizedBox(height: 12),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _name,
                          decoration: const InputDecoration(labelText: 'اسم المنشأة', prefixIcon: Icon(Icons.apartment_outlined)),
                          validator: (value) => value == null || value.trim().isEmpty ? 'أدخل اسم المنشأة' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textDirection: TextDirection.ltr,
                          decoration: const InputDecoration(labelText: 'البريد الرسمي', prefixIcon: Icon(Icons.email_outlined)),
                          validator: (value) {
                            final raw = value?.trim() ?? '';
                            if (raw.isEmpty) return null;
                            return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(raw) ? null : 'أدخل بريداً صحيحاً';
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          decoration: const InputDecoration(labelText: 'رقم الهاتف', prefixIcon: Icon(Icons.phone_outlined)),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                            label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ البيانات'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  _sectionTitle('حالة التشغيل', Icons.info_outline),
                  const SizedBox(height: 10),
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StatusLine(label: 'التخزين', value: 'SQLite محلي على هذا الجهاز'),
                          _StatusLine(label: 'التشفير المحلي', value: 'AES-256-GCM للجواز والهاتف'),
                          _StatusLine(label: 'المزامنة المركزية', value: 'غير مفعّلة في هذه الحزمة'),
                          _StatusLine(label: 'تسجيل دخول الموظفين', value: 'غير مفعّل في هذه الحزمة'),
                          _StatusLine(label: 'Gmail / Nusuk', value: 'لا يوجد اتصال خارجي مفعّل'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _sectionTitle('سجل التدقيق المحلي', Icons.history),
                  const SizedBox(height: 8),
                  if (_audit.isEmpty)
                    const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('لا توجد عمليات مسجلة بعد.')))
                  else
                    ..._audit.map((entry) => Card(
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.receipt_long_outlined),
                            title: Text(entry['action'] as String? ?? 'عملية'),
                            subtitle: Text('${entry['entity_type'] ?? ''} • ${entry['entity_id'] ?? ''}\n${entry['created_at'] ?? ''}\n${entry['details'] ?? ''}'),
                            isThreeLine: true,
                          ),
                        )),
                  const SizedBox(height: 16),
                  const Text(
                    'تنبيه: السجل محلي وليس سجل تدقيق مركزياً محمياً من تعديل مستخدم الجهاز. لا تستخدم بيانات جوازات حقيقية في تشغيل إنتاجي قبل إضافة المصادقة والصلاحيات والمزامنة والنسخ الاحتياطي المركزي.',
                    style: TextStyle(color: Colors.deepOrange, fontSize: 12, height: 1.6),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) => Row(
        children: [Icon(icon, color: const Color(0xFF1B6A67)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))],
      );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 125, child: Text(label, style: const TextStyle(color: Colors.blueGrey, fontSize: 12))),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
          ],
        ),
      );
}
