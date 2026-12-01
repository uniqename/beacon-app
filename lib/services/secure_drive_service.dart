import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// One file in the secure drive. Names in storage are codes and kinds only.
class SecureFile {
  final String path; // e.g. M-001/1733070000000_consent_form.pdf
  final String kind; // paper_form | consent_form | reference_letter | other
  final DateTime uploadedAt;

  const SecureFile({required this.path, required this.kind, required this.uploadedAt});

  String get fileName => path.split('/').last;
}

/// Private storage for paper originals, consent forms and reference letters.
/// Files are kept under the applicant code (M-001). The database rules allow
/// only signed-in admins to list, add, open or delete them.
class SecureDriveService {
  static const String bucket = 'secure-drive';

  static const Map<String, String> kinds = {
    'paper_form': 'Paper application form',
    'consent_form': 'Signed consent form',
    'reference_letter': 'Reference letter',
    'other': 'Other',
  };

  /// Applicant codes look like M-001. Anything else is refused, so no names can be used as folders.
  static final RegExp codePattern = RegExp(r'^M-\d{3,}$');

  static bool isValidCode(String code) => codePattern.hasMatch(code.trim());

  static sb.SupabaseStorageClient get _storage => sb.Supabase.instance.client.storage;

  static Future<List<SecureFile>> list(String code) async {
    final rows = await _storage.from(bucket).list(path: code.trim());
    final files = <SecureFile>[];
    for (final r in rows) {
      final name = r.name;
      final kind = _kindFromName(name);
      final ts = int.tryParse(name.split('_').first) ?? 0;
      files.add(SecureFile(
        path: '${code.trim()}/$name',
        kind: kind,
        uploadedAt: DateTime.fromMillisecondsSinceEpoch(ts, isUtc: true).toLocal(),
      ));
    }
    files.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
    return files;
  }

  static Future<String> upload({
    required String code,
    required String kind,
    required List<int> bytes,
    required String extension,
  }) async {
    if (!isValidCode(code)) throw ArgumentError('Use the applicant code, like M-001.');
    if (!kinds.containsKey(kind)) throw ArgumentError('Unknown file kind.');
    final ext = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final path = '${code.trim()}/${stamp}_$kind.${ext.isEmpty ? 'bin' : ext}';
    await _storage.from(bucket).uploadBinary(
          path,
          bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
          fileOptions: const sb.FileOptions(upsert: false),
        );
    return path;
  }

  /// Short-lived link (five minutes) for an admin to open one file.
  static Future<String> openUrl(String path) async {
    return _storage.from(bucket).createSignedUrl(path, 300);
  }

  static Future<void> delete(String path) async {
    await _storage.from(bucket).remove([path]);
  }

  static String _kindFromName(String name) {
    for (final k in kinds.keys) {
      if (name.contains('_$k.')) return k;
    }
    return 'other';
  }
}
