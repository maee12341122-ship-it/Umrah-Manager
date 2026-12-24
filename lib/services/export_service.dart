import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:share_plus/share_plus.dart';

import '../models/pilgrim.dart';

class ExportColumn {
  const ExportColumn(this.key, this.label, this.value);

  final String key;
  final String label;
  final String Function(Pilgrim) value;

  static final List<ExportColumn> all = [
    ExportColumn('file', 'رقم الملف', (pilgrim) => pilgrim.fileNumber),
    ExportColumn('name', 'الاسم الكامل', (pilgrim) => pilgrim.fullName),
    ExportColumn('passport', 'رقم الجواز', (pilgrim) => pilgrim.passportNumber),
    ExportColumn('nationality', 'الجنسية', (pilgrim) => pilgrim.nationality),
    ExportColumn('phone', 'رقم الجوال', (pilgrim) => pilgrim.phone),
    ExportColumn('email', 'البريد الإلكتروني', (pilgrim) => pilgrim.email),
    ExportColumn('travel', 'تاريخ السفر', (pilgrim) => pilgrim.travelDate),
    ExportColumn(
      'passportExpiry',
      'انتهاء الجواز',
      (pilgrim) => pilgrim.passportExpiry,
    ),
    ExportColumn(
      'applicationStatus',
      'حالة الطلب',
      (pilgrim) => pilgrim.applicationStatus,
    ),
    ExportColumn('fileStatus', 'حالة الملف', (pilgrim) => pilgrim.fileStatus),
    ExportColumn('notes', 'ملاحظات', (pilgrim) => pilgrim.notes),
  ];
}

enum ExportFormat {
  csv,
  xlsx,
}

class ExportService {
  const ExportService._();

  static const ExportService instance = ExportService._();

  Future<XFile> createFile({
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
        (pilgrim) => columns
            .map((column) => column.value(pilgrim))
            .toList(),
      ),
    ];

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');

    if (format == ExportFormat.csv) {
      final safeCsvRows = rows
          .map((row) => row.map(_protectCsvFormula).toList())
          .toList(growable: false);
      final csvText = Csv(fieldDelimiter: ';', lineDelimiter: '\r\n').encode(safeCsvRows);
      final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csvText)]);
      return XFile.fromData(
        bytes,
        name: 'umrah_pilgrims_$timestamp.csv',
        mimeType: 'text/csv',
      );
    }

    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'المعتمرون');
    final sheet = excel['المعتمرون'];
    for (final row in rows) {
      sheet.appendRow(row.map((value) => TextCellValue(value)).toList());
    }
    final bytes = excel.save();
    if (bytes == null || bytes.isEmpty) {
      throw StateError('لم يتم إنشاء ملف Excel.');
    }
    return XFile.fromData(
      Uint8List.fromList(bytes),
      name: 'umrah_pilgrims_$timestamp.xlsx',
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  String _protectCsvFormula(String value) {
    final firstVisible = value.trimLeft();

    if (RegExp(r'^[=+@\-]').hasMatch(firstVisible)) {
      return "'$value";
    }

    return value;
  }

  Future<void> shareFile(XFile file) async {
    await SharePlus.instance.share(
      ShareParams(
        title: 'تصدير بيانات المعتمرين',
        files: [file],
      ),
    );
  }
}
