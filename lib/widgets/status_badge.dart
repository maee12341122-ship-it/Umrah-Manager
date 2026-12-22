import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      'مكتمل' => const Color(0xFF21865A),
      'قيد المعالجة' => const Color(0xFF2876B8),
      'جديد' || 'بانتظار التحقق' => const Color(0xFFB17A19),
      'مرفوض' || 'يحتاج إلى مراجعة' => const Color(0xFFB34B4B),
      _ => const Color(0xFF697586),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        status,
        style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}
