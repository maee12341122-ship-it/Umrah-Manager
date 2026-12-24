import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/app_database.dart';
import '../models/pilgrim.dart';
import '../services/export_service.dart';
import '../widgets/status_badge.dart';
import 'pilgrim_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _loading = true;
  bool _loadingMore = false;
  int _totalMatches = 0;
  int _loadSequence = 0;
  static const int _pageSize = 60;
  DashboardStats? _stats;
  List<Pilgrim> _pilgrims = [];
  List<Pilgrim> _recent = [];
  String _search = '';
  String _statusFilter = 'الكل';
  Timer? _searchTimer;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadPilgrims();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    try {
      final stats = await AppDatabase.instance.getDashboardStats();
      final recent = await AppDatabase.instance.getRecentPilgrims();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _recent = recent;
      });
    } catch (error) {
      _showSnack('تعذر تحديث لوحة التحكم: $error');
    }
  }

  Future<void> _loadPilgrims({bool append = false}) async {
    if (append && (_loadingMore || _pilgrims.length >= _totalMatches)) return;
    final requestSequence = ++_loadSequence;
    if (append && mounted) setState(() => _loadingMore = true);
    try {
      final offset = append ? _pilgrims.length : 0;
      final records = await AppDatabase.instance.getPilgrims(
        search: _search,
        status: _statusFilter,
        limit: _pageSize,
        offset: offset,
      );
      final total = await AppDatabase.instance.countPilgrims(
        search: _search,
        status: _statusFilter,
      );
      if (!mounted || requestSequence != _loadSequence) return;
      setState(() {
        _pilgrims = append ? [..._pilgrims, ...records] : records;
        _totalMatches = total;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestSequence != _loadSequence) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
      _showSnack('تعذر تحميل الملفات: $error');
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([_loadDashboard(), _loadPilgrims()]);
  }

  void _onSearchChanged(String value) {
    _search = value;
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 280), _loadPilgrims);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm({Pilgrim? pilgrim}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PilgrimFormScreen(pilgrim: pilgrim)),
    );
    if (!mounted) return;
    if (saved == true) {
      await _refreshAll();
      _showSnack(pilgrim == null ? 'تم إنشاء ملف المعتمر بنجاح' : 'تم تحديث بيانات الملف');
    }
  }

  Future<void> _copyEmail(Pilgrim pilgrim) async {
    await Clipboard.setData(ClipboardData(text: pilgrim.email));
    _showSnack('تم نسخ البريد: ${pilgrim.email}');
  }

  Future<void> _confirmAndArchive(Pilgrim pilgrim) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.archive_outlined, color: Color(0xFF986A1E), size: 30),
        title: const Text('أرشفة ملف المعتمر؟'),
        content: Text(
          'سيتم إخفاء ملف ${pilgrim.fullName} (${pilgrim.fileNumber}) من القائمة النشطة، مع الاحتفاظ بالملف وطلباته وتصاريحه لاستعادته لاحقاً.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('أرشفة الملف'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    await AppDatabase.instance.archivePilgrim(pilgrim.id);
    if (!mounted) return;
    await _refreshAll();
    _showSnack('تمت أرشفة الملف مع الاحتفاظ بجميع بياناته');
  }

  Future<void> _openArchive() async {
    try {
      final archived = await AppDatabase.instance.getArchivedPilgrims();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('أرشيف الملفات'),
            content: SizedBox(
              width: 480,
              child: archived.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text('لا توجد ملفات مؤرشفة.'),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 420),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: archived.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final pilgrim = archived[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(pilgrim.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(pilgrim.fileNumber),
                            trailing: IconButton(
                              tooltip: 'استعادة الملف',
                              icon: const Icon(Icons.restore_rounded, color: UmrahManagerApp.primary),
                              onPressed: () async {
                                await AppDatabase.instance.restorePilgrim(pilgrim.id);
                                if (!dialogContext.mounted) return;
                                Navigator.pop(dialogContext);
                                await _refreshAll();
                                _showSnack('تمت استعادة الملف ${pilgrim.fileNumber}');
                              },
                            ),
                          );
                        },
                      ),
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إغلاق'),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      _showSnack('تعذر فتح الأرشيف: $error');
    }
  }

  Future<void> _showDetails(Pilgrim pilgrim) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.86),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      height: 4,
                      width: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDE3E8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 25,
                        backgroundColor: const Color(0xFFE9F2F1),
                        child: const Icon(Icons.person_rounded, color: UmrahManagerApp.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pilgrim.fullName,
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                            const SizedBox(height: 3),
                            Text(pilgrim.fileNumber,
                                style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
                          ],
                        ),
                      ),
                      StatusBadge(status: pilgrim.applicationStatus),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _detailSection('معلومات المعتمر', [
                    _detailRow('رقم الجواز', pilgrim.passportNumber, ltr: true),
                    _detailRow('الجنسية', pilgrim.nationality),
                    _detailRow('رقم الجوال', pilgrim.phone, ltr: true),
                    _detailRow('تاريخ الميلاد', _displayDate(pilgrim.dateOfBirth)),
                    _detailRow('تاريخ انتهاء الجواز', _displayDate(pilgrim.passportExpiry)),
                    _detailRow('تاريخ السفر', _displayDate(pilgrim.travelDate)),
                    _detailRow('حالة الملف', pilgrim.fileStatus),
                  ]),
                  const SizedBox(height: 14),
                  _detailSection('البريد المرتبط', [
                    _detailRow('العنوان', pilgrim.email, ltr: true),
                    _detailRow(
                      'الحالة',
                      pilgrim.email.isEmpty
                          ? 'لا يوجد عنوان بريد مرتبط'
                          : pilgrim.email.endsWith('@example.invalid')
                              ? 'عنوان قديم غير قابل لاستقبال الرسائل'
                              : 'عنوان مسجل - الاستقبال غير مفعّل',
                    ),
                  ]),
                  if (pilgrim.notes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _detailSection('ملاحظات', [Text(pilgrim.notes)]),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: pilgrim.email.isEmpty
                              ? null
                              : () {
                                  Navigator.pop(sheetContext);
                                  _copyEmail(pilgrim);
                                },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('نسخ البريد'),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _openForm(pilgrim: pilgrim);
                          },
                          icon: const Icon(Icons.edit_rounded, size: 18),
                          label: const Text('تعديل'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _confirmAndArchive(pilgrim);
                      },
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFF986A1E)),
                      icon: const Icon(Icons.archive_outlined, size: 18),
                      label: const Text('أرشفة الملف'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _displayDate(String value) {
    if (value.isEmpty) return 'غير محدد';
    return value;
  }

  Widget _detailSection(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: UmrahManagerApp.navy)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: const TextStyle(color: Color(0xFF778394), fontSize: 11)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              textDirection: ltr ? TextDirection.ltr : null,
              textAlign: ltr ? TextAlign.left : TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startExport() async {
    final exportRecords = await AppDatabase.instance.getPilgrims(
      search: _search,
      status: _statusFilter,
    );
    if (!mounted) return;
    if (exportRecords.isEmpty) {
      _showSnack('لا توجد سجلات لتصديرها');
      return;
    }

    final request = await showDialog<ExportRequest>(
      context: context,
      builder: (_) => const ExportOptionsDialog(),
    );
    if (request == null || !mounted) return;

    try {
      final file = await ExportService.instance.createFile(
        pilgrims: exportRecords,
        selectedColumns: request.selectedColumns,
        format: request.format,
      );
      await ExportService.instance.shareFile(file);
      if (!mounted) return;
      _showSnack('تم تجهيز الملف: ${file.uri.pathSegments.last}');
    } catch (error) {
      _showSnack('تعذر تصدير البيانات: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: UmrahManagerApp.navy,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.mosque_rounded, color: UmrahManagerApp.gold, size: 22),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Umrah Manager', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                  Text('نظام إدارة المعتمرين',
                      style: TextStyle(fontSize: 10, color: Colors.blueGrey, fontWeight: FontWeight.w500)),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'الأرشيف واستعادة الملفات',
              onPressed: _openArchive,
              icon: const Icon(Icons.archive_outlined),
            ),
            IconButton(
              tooltip: 'تصدير البيانات',
              onPressed: _startExport,
              icon: const Icon(Icons.file_download_outlined),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: IndexedStack(
          index: _selectedIndex,
          children: [_dashboardBody(), _pilgrimsBody()],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openForm(),
          backgroundColor: UmrahManagerApp.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('إضافة معتمر', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) => setState(() => _selectedIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.space_dashboard_outlined),
              selectedIcon: Icon(Icons.space_dashboard_rounded),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_alt_outlined),
              selectedIcon: Icon(Icons.people_alt_rounded),
              label: 'المعتمرون',
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashboardBody() {
    final stats = _stats;
    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
        children: [
          _welcomeCard(),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text('ملخص الأداء',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: UmrahManagerApp.navy)),
              ),
              Text('بيانات الجهاز الحالي',
                  style: TextStyle(fontSize: 10, color: Colors.blueGrey.shade400)),
            ],
          ),
          const SizedBox(height: 12),
          if (stats == null)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _statCard('إجمالي المعتمرين', stats.totalPilgrims, Icons.groups_rounded,
                        const Color(0xFF1B6A67), width),
                    _statCard('طلبات جديدة', stats.newApplications, Icons.fiber_new_rounded,
                        const Color(0xFFB17A19), width),
                    _statCard('قيد المعالجة', stats.processingApplications, Icons.sync_rounded,
                        const Color(0xFF2876B8), width),
                    _statCard('الطلبات المكتملة', stats.completedApplications, Icons.task_alt_rounded,
                        const Color(0xFF21865A), width),
                    _statCard('تحتاج متابعة', stats.delayedApplications, Icons.error_outline_rounded,
                        const Color(0xFFB34B4B), width),
                    _statCard('التصاريح المسجلة', stats.permits, Icons.verified_outlined,
                        const Color(0xFF6F5AA8), width),
                    _statCard('الرسائل الواردة', stats.messages, Icons.mark_email_unread_outlined,
                        const Color(0xFF487B9D), width),
                    _statCard('ملفات أضيفت اليوم', stats.todayRecords, Icons.today_rounded,
                        const Color(0xFF9A7132), width),
                    _statCard('ملفات هذا الشهر', stats.monthRecords, Icons.calendar_month_rounded,
                        const Color(0xFF71599E), width),
                  ],
                );
              },
            ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text('أحدث الملفات',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: UmrahManagerApp.navy)),
              ),
              TextButton(
                onPressed: () => setState(() => _selectedIndex = 1),
                child: const Text('عرض الكل'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_recent.isEmpty)
            _emptyCard('لا توجد ملفات بعد', 'ابدأ بإضافة أول معتمر إلى النظام.')
          else
            ..._recent.map(_pilgrimCard),
          const SizedBox(height: 12),
          _integrationNotice(),
        ],
      ),
    );
  }

  Widget _welcomeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF142B4A), Color(0xFF1B6A67)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(color: UmrahManagerApp.navy.withValues(alpha: 0.13), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'إدارة منظمة.. ومتابعة أسهل',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 17, fontWeight: FontWeight.w900),
                ),
              ),
              const Icon(Icons.auto_awesome_rounded, color: UmrahManagerApp.gold, size: 25),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'تابع ملفات المعتمرين وطلباتِهم من مكان واحد، وابحث عن أي ملف خلال ثوانٍ.',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.76), height: 1.7, fontSize: 11.5),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _heroMetric('${_stats?.totalPilgrims ?? 0}', 'إجمالي الملفات'),
              const SizedBox(width: 25),
              _heroMetric('${_stats?.todayRecords ?? 0}', 'أضيفت اليوم'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroMetric(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.68), fontSize: 10)),
      ],
    );
  }

  Widget _statCard(String title, int value, IconData icon, Color color, double width) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE9EDF2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(height: 12),
            Text(value.toString(),
                style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: UmrahManagerApp.navy)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 10.5, color: Color(0xFF788494), fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _integrationNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EB),
        border: Border.all(color: const Color(0xFFF0E0BB)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, color: Color(0xFF986A1E), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'التكامل مع نسك وGmail غير مفعّل. هذه النسخة تعمل محلياً فقط، ولن تنشئ حسابات أو ترسل طلبات إلى منصة نسك.',
              style: TextStyle(color: Color(0xFF78551D), fontSize: 11, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pilgrimsBody() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'ابحث بالاسم، رقم الملف، الجواز، الهاتف أو البريد...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'مسح البحث',
                    onPressed: () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.filter_alt_outlined, color: Colors.blueGrey, size: 18),
                  const SizedBox(width: 7),
                  const Text('حالة الطلب', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _statusFilter,
                      isDense: true,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 7)),
                      items: ['الكل', ...Pilgrim.applicationStatuses]
                          .map((status) => DropdownMenuItem(value: status, child: Text(status, style: const TextStyle(fontSize: 12))))
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _statusFilter = value);
                        _loadPilgrims();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('${_pilgrims.length} من $_totalMatches ملف', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _startExport,
                    icon: const Icon(Icons.file_download_outlined, size: 17),
                    label: const Text('تصدير النتائج'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _pilgrims.isEmpty
                  ? _emptyCard('لا توجد نتائج مطابقة', 'غيّر كلمة البحث أو حالة الطلب.')
                  : RefreshIndicator(
                      onRefresh: _refreshAll,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 105),
                        itemCount: _pilgrims.length + (_pilgrims.length < _totalMatches ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          if (index < _pilgrims.length) return _pilgrimCard(_pilgrims[index]);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: Center(
                              child: OutlinedButton.icon(
                                onPressed: _loadingMore ? null : () => _loadPilgrims(append: true),
                                icon: _loadingMore
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.expand_more_rounded),
                                label: Text(_loadingMore ? 'جارٍ تحميل الملفات...' : 'تحميل 60 ملفاً إضافياً'),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _pilgrimCard(Pilgrim pilgrim) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showDetails(pilgrim),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                height: 43,
                width: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2F1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.person_outline_rounded, color: UmrahManagerApp.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pilgrim.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('${pilgrim.fileNumber}  •  ${pilgrim.nationality.isEmpty ? 'غير محدد' : pilgrim.nationality}',
                        style: const TextStyle(fontSize: 10, color: Color(0xFF8390A0))),
                    const SizedBox(height: 7),
                    StatusBadge(status: pilgrim.applicationStatus),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Column(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'نسخ البريد',
                    onPressed: () => _copyEmail(pilgrim),
                    icon: const Icon(Icons.content_copy_rounded, size: 18, color: UmrahManagerApp.primary),
                  ),
                  const Icon(Icons.chevron_left_rounded, color: Color(0xFF9AA4B1)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyCard(String title, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 62,
              width: 62,
              decoration: BoxDecoration(color: const Color(0xFFEAF2F1), borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.folder_open_rounded, color: UmrahManagerApp.primary, size: 28),
            ),
            const SizedBox(height: 13),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
            const SizedBox(height: 5),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF8390A0), fontSize: 11, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

class ExportRequest {
  const ExportRequest({required this.format, required this.selectedColumns});
  final ExportFormat format;
  final Set<String> selectedColumns;
}

class ExportOptionsDialog extends StatefulWidget {
  const ExportOptionsDialog({super.key});

  @override
  State<ExportOptionsDialog> createState() => _ExportOptionsDialogState();
}

class _ExportOptionsDialogState extends State<ExportOptionsDialog> {
  late final Set<String> _selected = ExportColumn.all.map((column) => column.key).toSet();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('تصدير بيانات المعتمرين'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('اختر الأعمدة التي تريد تضمينها:',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                const SizedBox(height: 8),
                ...ExportColumn.all.map(
                  (column) => CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(column.label, style: const TextStyle(fontSize: 12)),
                    value: _selected.contains(column.key),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selected.add(column.key);
                        } else {
                          _selected.remove(column.key);
                        }
                      });
                    },
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'تنبيه: ملفات التصدير تحتوي بيانات شخصية غير مشفّرة. شاركها مع الموظفين المخوّلين فقط.',
                  style: TextStyle(fontSize: 10, color: Color(0xFF9A6B24), height: 1.5),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          OutlinedButton.icon(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      ExportRequest(format: ExportFormat.csv, selectedColumns: Set.of(_selected)),
                    ),
            icon: const Icon(Icons.table_chart_outlined, size: 17),
            label: const Text('CSV'),
          ),
          FilledButton.icon(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      ExportRequest(format: ExportFormat.xlsx, selectedColumns: Set.of(_selected)),
                    ),
            icon: const Icon(Icons.grid_on_rounded, size: 17),
            label: const Text('Excel'),
          ),
        ],
      ),
    );
  }
}
