import 'package:flutter/material.dart';

import '../app.dart';
import '../data/app_database.dart';
import '../models/pilgrim.dart';

class OperationsScreen extends StatelessWidget {
  const OperationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const Material(
            color: Colors.white,
            child: TabBar(
              tabs: [
                Tab(icon: Icon(Icons.assignment_outlined), text: 'الطلبات'),
                Tab(icon: Icon(Icons.verified_outlined), text: 'التصاريح'),
              ],
              labelColor: UmrahManagerApp.primary,
              unselectedLabelColor: Colors.blueGrey,
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _OperationList(kind: _OperationKind.application),
                _OperationList(kind: _OperationKind.permit),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _OperationKind { application, permit }

class _OperationList extends StatefulWidget {
  const _OperationList({required this.kind});
  final _OperationKind kind;

  @override
  State<_OperationList> createState() => _OperationListState();
}

class _OperationListState extends State<_OperationList> {
  bool _loading = true;
  List<Map<String, Object?>> _records = [];
  String _status = 'الكل';

  bool get _isApplication => widget.kind == _OperationKind.application;
  List<String> get _statuses => _isApplication
      ? const ['جديد', 'بانتظار التحقق', 'قيد المعالجة', 'مكتمل', 'مرفوض', 'يحتاج إلى مراجعة']
      : const ['غير مسجل', 'قيد الإصدار', 'صادر', 'منتهي', 'ملغي'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final records = _isApplication
          ? await AppDatabase.instance.getApplications(status: _status)
          : await AppDatabase.instance.getPermits(status: _status);
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('تعذر تحميل السجلات: $error');
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _openEditor({Map<String, Object?>? record}) async {
    final pilgrims = await AppDatabase.instance.getPilgrims(limit: 500);
    if (!mounted) return;
    if (pilgrims.isEmpty) {
      _message('أضف ملف معتمر أولاً قبل تسجيل ${_isApplication ? 'طلب' : 'تصريح'}.');
      return;
    }

    final formKey = GlobalKey<FormState>();
    String selectedPilgrim = record?['pilgrim_id'] as String? ?? pilgrims.first.id;
    String selectedStatus = record?['status'] as String? ?? _statuses.first;
    final reference = TextEditingController(
      text: (record?[_isApplication ? 'request_number' : 'permit_reference'] as String?) ?? '',
    );
    final notes = TextEditingController(
      text: (record?[_isApplication ? 'employee_notes' : 'notes'] as String?) ?? '',
    );
    final assignedTo = TextEditingController(text: record?['assigned_to'] as String? ?? '');
    final issuedAt = TextEditingController(text: record?['issued_at'] as String? ?? DateTime.now().toIso8601String().substring(0, 10));
    final expiresAt = TextEditingController(text: record?['expires_at'] as String? ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(record == null
              ? (_isApplication ? 'تسجيل طلب جديد' : 'تسجيل تصريح جديد')
              : (_isApplication ? 'تعديل الطلب' : 'تعديل التصريح')),
          content: SizedBox(
            width: 430,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: selectedPilgrim,
                      decoration: const InputDecoration(labelText: 'ملف المعتمر'),
                      items: pilgrims.map((p) => DropdownMenuItem(value: p.id, child: Text('${p.fullName} — ${p.fileNumber}', overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: record == null ? (value) { if (value != null) setDialogState(() => selectedPilgrim = value); } : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: reference,
                      decoration: InputDecoration(labelText: _isApplication ? 'رقم الطلب (يُنشأ تلقائياً إن تركته فارغاً)' : 'مرجع التصريح'),
                      validator: (value) => !_isApplication && (value == null || value.trim().isEmpty) ? 'أدخل مرجع التصريح' : null,
                    ),
                    if (!_isApplication) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: issuedAt,
                        decoration: const InputDecoration(labelText: 'تاريخ الإصدار YYYY-MM-DD'),
                        validator: (value) => DateTime.tryParse(value?.trim() ?? '') == null ? 'أدخل تاريخ إصدار صحيحاً' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: expiresAt,
                        decoration: const InputDecoration(labelText: 'تاريخ الانتهاء YYYY-MM-DD'),
                        validator: (value) {
                          final raw = value?.trim() ?? '';
                          if (raw.isEmpty) return null;
                          final expiry = DateTime.tryParse(raw);
                          final issue = DateTime.tryParse(issuedAt.text.trim());
                          if (expiry == null) return 'أدخل تاريخ انتهاء صحيحاً';
                          if (issue != null && expiry.isBefore(issue)) return 'تاريخ الانتهاء يسبق الإصدار';
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      decoration: const InputDecoration(labelText: 'الحالة'),
                      items: _statuses.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (value) { if (value != null) setDialogState(() => selectedStatus = value); },
                    ),
                    if (_isApplication) ...[
                      const SizedBox(height: 12),
                      TextFormField(controller: assignedTo, decoration: const InputDecoration(labelText: 'الموظف المسؤول')),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(controller: notes, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'ملاحظات')),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  if (_isApplication) {
                    if (record == null) {
                      await AppDatabase.instance.createApplication(
                        pilgrimId: selectedPilgrim,
                        status: selectedStatus,
                        requestNumber: reference.text,
                        notes: notes.text,
                        assignedTo: assignedTo.text,
                      );
                    } else {
                      await AppDatabase.instance.updateApplication(
                        id: record['id'] as String,
                        status: selectedStatus,
                        notes: notes.text,
                        assignedTo: assignedTo.text,
                      );
                    }
                  } else if (record == null) {
                    await AppDatabase.instance.createPermit(
                      pilgrimId: selectedPilgrim,
                      reference: reference.text,
                      issuedAt: issuedAt.text.trim(),
                      expiresAt: expiresAt.text.trim(),
                      status: selectedStatus,
                      notes: notes.text,
                    );
                  } else {
                    await AppDatabase.instance.updatePermit(
                      id: record['id'] as String,
                      reference: reference.text,
                      issuedAt: issuedAt.text.trim(),
                      expiresAt: expiresAt.text.trim(),
                      status: selectedStatus,
                      notes: notes.text,
                    );
                  }
                  if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $error')));
                  }
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    reference.dispose();
    notes.dispose();
    assignedTo.dispose();
    issuedAt.dispose();
    expiresAt.dispose();
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _status,
                  isDense: true,
                  decoration: const InputDecoration(labelText: 'تصفية حسب الحالة'),
                  items: ['الكل', ..._statuses].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (value) { if (value != null) { setState(() => _status = value); _load(); } },
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: Text(_isApplication ? 'طلب' : 'تصريح'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _records.isEmpty
                  ? Center(child: Text(_isApplication ? 'لا توجد طلبات مسجلة بعد' : 'لا توجد تصاريح مسجلة بعد'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _records.length,
                        separatorBuilder: (_, index) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final record = _records[index];
                          final id = record['id'] as String;
                          final title = record['pilgrim_name'] as String? ?? 'معتمر';
                          final subtitle = _isApplication
                              ? (record['request_number'] as String? ?? '')
                              : (record['permit_reference'] as String? ?? '');
                          final secondaryText = _isApplication
                              ? (record['assigned_to'] as String? ?? 'لم يحدد موظف مسؤول')
                              : 'الإصدار: ${record['issued_at'] ?? '—'}  •  الانتهاء: ${record['expires_at'] ?? '—'}';
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: UmrahManagerApp.primary.withValues(alpha: .10),
                                child: Icon(_isApplication ? Icons.assignment_outlined : Icons.verified_outlined, color: UmrahManagerApp.primary),
                              ),
                              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text('$subtitle\n${record['pilgrim_file_number'] ?? ''}  •  ${record['status'] ?? ''}\n$secondaryText'),
                              isThreeLine: true,
                              trailing: IconButton(
                                tooltip: 'تعديل',
                                onPressed: () => _openEditor(record: record),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              onTap: () async {
                                final history = await AppDatabase.instance.getWorkflowHistory(_isApplication ? 'application' : 'permit', id);
                                if (!context.mounted) return;
                                showModalBottomSheet<void>(
                                  context: context,
                                  builder: (ctx) => SafeArea(
                                    child: ListView(
                                      padding: const EdgeInsets.all(18),
                                      children: [
                                        Text('سجل تغييرات ${_isApplication ? 'الطلب' : 'التصريح'}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                                        const SizedBox(height: 12),
                                        if (history.isEmpty) const Text('لا يوجد سجل تغييرات.'),
                                        ...history.map((event) => ListTile(
                                          dense: true,
                                          leading: const Icon(Icons.history),
                                          title: Text('${event['from_status'] ?? 'بداية'} ← ${event['to_status'] ?? ''}'),
                                          subtitle: Text('${event['created_at'] ?? ''}\n${event['note'] ?? ''}'),
                                        )),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
