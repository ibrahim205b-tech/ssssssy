import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../app/app_settings.dart';
import '../core/app_exception.dart';
import 'database.dart';

/// Creates consistent, validated database snapshots and restores them.
/// Existing backup files are never overwritten: names get a numeric suffix instead.
class BackupService {
  BackupService({required this.db, required this.prefs});

  final Database db;
  final SharedPreferences prefs;

  Future<Directory> backupDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'alhajji_backups'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<File> createBackup() async {
    final dir = await backupDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    var target = p.join(dir.path, 'alhajji_backup_$stamp.db');
    var counter = 1;
    while (await File(target).exists()) {
      target = p.join(dir.path, 'alhajji_backup_${stamp}_$counter.db');
      counter++;
    }
    // VACUUM INTO writes a consistent copy even while the database is open.
    await db.execute('VACUUM INTO ?', [target]);
    if (!await AppDatabase.validateBackupFile(target)) {
      await File(target).delete();
      throw const AppException('فشل التحقق من النسخة الاحتياطية، لم يتم حفظها');
    }
    await prefs.setString(
      SettingKeys.lastBackupAt,
      DateTime.now().toUtc().toIso8601String(),
    );
    return File(target);
  }

  /// Replaces the live database with [sourcePath]. The current database is first copied to a
  /// safety file. The database handle is closed, so the app must be restarted afterwards.
  /// Returns the path of the safety copy.
  Future<String> restoreFrom(String sourcePath) async {
    if (!await AppDatabase.validateBackupFile(sourcePath)) {
      throw const AppException('الملف ليس نسخة صالحة من صرفيات الحجي');
    }
    final dir = await backupDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final safety = p.join(dir.path, 'before_restore_$stamp.db');
    await db.execute('VACUUM INTO ?', [safety]);

    final livePath = db.path;
    await db.close();
    await File(sourcePath).copy(livePath);
    return safety;
  }
}
