import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:csv/csv.dart';
import 'package:excel_ce/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/pilgrim.dart';

class ExportColumn {
  const ExportColumn(this.key, this.label, this.value);

  final String key;
  final String label;
  final String Function(Pilgrim) value;

  static const List<ExportColumn> all = [
    ExportColumn('file', 'رقم الملف', (p) => p.fileNumber),
    ExportColumn('name', 'الاسم الكامل', (p) => p.fullName),
    ExportColumn('passport', 'رقم الجواز', (p) => p.passportNumber),
    ExportColumn('nationality', 'الجنسية', (p) => p.nationality),
    ExportColumn('phone', 'رقم الجوال', (p) => p.phone),
    ExportColumn('email', 'البريد الإلكتروني', (p) => p.email),
    ExportColumn('travel', 'تاريخ السفر', (p) => p.travelDate),
    ExportColumn('passportExpiry', 'انتهاء الجواز', (p) => p.passportExpiry),
    ExportColumn('applicationStatus', 'حالة الطلب', (p) => p.applicationStatus),
    ExportColumn('fileStatus', 'حالة الملف', (p) => p.fileStatus),
    ExportColumn('notes', 'ملاحظات', (p) => p.notes),
  ];
}

enum ExportFormat { csv, xlsx }

class ExportService {
  const ExportService._();
  static const ExportService instance = ExportService._();

  Future<File> createFile({
    required List<Pilgrim> pilgrims,
    required Set<String> selectedColumns,
    required ExportFormat format,
  }) async {
    if (selectedColumns.isEmpty) {
      throw ArgumentError('اختر عموداً واحداً على الأقل.');
    }

    final columns = ExportColumn.all
        .where((column) => selectedColumns.contains(column.key))
        .toList();
    final rows = <List<String>>[
      columns.map((column) => column.label).toList(),
      ...pilgrims.map(
        (pilgrim) => columns.map((column) => column.value(pilgrim)).toList(),
      ),
    ];

    final documents = await getApplicationDocumentsDirectory();
    final exportDirectory = Directory(p.join(documents.path, 'exports'));
    await exportDirectory.create(recursive: true);
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;

    if (format == ExportFormat.csv) {
      final safeCsvRows = rows
          .map((row) => row.map(_protectCsvFormula).toList())
          .toList(growable: false);
      final csvText = Csv(fieldDelimiter: ';', lineDelimiter: '\r\n').encode(safeCsvRows);
      final file = File(p.join(exportDirectory.path, 'umrah_pilgrims_$timestamp.csv'));
      // UTF-8 BOM helps spreadsheet applications display Arabic correctly.
      await file.writeAsBytes([0xEF, 0xBB, 0xBF, ...utf8.encode(csvText)], flush: true);
      return file;
    }

    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'المعتمرون');
    final sheet = excel['المعتمرون'];
    sheet.rtl = true;
    for (final row in rows) {
      sheet.appendRow(row.map((value) => TextCellValue(value)).toList());
    }
    final bytes = excel.save();
    if (bytes == null || bytes.isEmpty) {
      throw StateError('لم يتم إنشاء ملف Excel.');
    }
    final file = File(p.join(exportDirectory.path, 'umrah_pilgrims_$timestamp.xlsx'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  String _protectCsvFormula(String value) {
    final firstVisible = value.trimLeft();
    if (RegExp(r'^[=+@\-]').hasMatch(firstVisible)) return '\'$value';
    return value;
  }

  Future<void> shareFile(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        title: 'تصدير بيانات المعتمرين',
        files: [XFile.fileSystem(path: file.path)],
      ),
    );
  }
}
