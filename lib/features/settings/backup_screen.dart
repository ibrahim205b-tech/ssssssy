import 'dart:io';

import 'package:flutter/services.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/app_settings.dart';
import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/app_exception.dart';
import '../../core/baghdad_time.dart';
import '../../data/backup_service.dart';
import '../../shared/widgets.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  BackupService _service() => BackupService(
    db: ref.read(databaseProvider),
    prefs: ref.read(sharedPrefsProvider),
  );

  String _lastBackupLabel() {
    final raw = ref
        .read(sharedPrefsProvider)
        .getString(SettingKeys.lastBackupAt);
    if (raw == null) return 'لم يتم إنشاء نسخة بعد';
    return BaghdadTime.displayDateTime(DateTime.parse(raw));
  }

  Future<void> _createBackup() async {
    setState(() => _busy = true);
    try {
      final file = await _service().createBackup();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/octet-stream')],
          subject: 'نسخة احتياطية - صرفيات الحجي',
          text: 'نسخة احتياطية من بيانات صرفيات الحجي. احفظها في مكان آمن.',
        ),
      );
      if (mounted) {
        setState(() {});
        showSnack(
          context,
          'تم إنشاء النسخة الاحتياطية (${file.uri.pathSegments.last})',
        );
      }
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, 'تعذر إنشاء النسخة: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db'],
    );
    final path = picked.isEmpty ? null : picked.first.path;
    if (path == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: const Text(
          'سيتم استبدال كل البيانات الحالية بمحتوى النسخة المختارة. '
          'سيتم حفظ نسخة من البيانات الحالية قبل الاستعادة. '
          'بعد الاستعادة يجب إغلاق التطبيق وإعادة فتحه.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final safety = await _service().restoreFrom(path);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('تمت الاستعادة'),
          content: Text(
            'أغلق التطبيق وأعد فتحه لتحميل البيانات.\nنسخة ما قبل الاستعادة: ${File(safety).uri.pathSegments.last}',
          ),
          actions: [
            FilledButton(
              onPressed: () => SystemNavigator.pop(),
              child: const Text('إغلاق التطبيق'),
            ),
          ],
        ),
      );
    } on AppException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (e) {
      if (mounted) showSnack(context, 'فشلت الاستعادة: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SharedPreferences prefs = ref.watch(sharedPrefsProvider);
    final lastRaw = prefs.getString(SettingKeys.lastBackupAt);
    return Scaffold(
      appBar: AppBar(title: const Text('النسخ الاحتياطي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'حالة النسخ الاحتياطي',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    lastRaw == null
                        ? 'لم يتم إنشاء نسخة بعد'
                        : 'آخر نسخة: ${_lastBackupLabel()}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'النسخة تحتوي كل الصرفيات والمبيعات والمستخدمين وسجل التغييرات. تُحفظ بصيغة ملف قاعدة بيانات، وتتم مشاركتها لتحفظها خارج الجهاز.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _createBackup,
            icon: const Icon(Icons.backup_rounded),
            label: Text(_busy ? 'جارٍ العمل...' : 'إنشاء نسخة ومشاركتها'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _restore,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.expense,
              side: const BorderSide(color: AppColors.expense),
            ),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('استعادة من ملف نسخة'),
          ),
        ],
      ),
    );
  }
}
