import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/mentor_application_service.dart';
import '../../services/secure_drive_service.dart';

const _orange = Color(0xFFF0562D);

/// Admin-only secure drive for paper originals, consent forms and reference letters.
/// Files are found by applicant code (M-001). Names are never used.
class SecureDriveScreen extends StatefulWidget {
  const SecureDriveScreen({super.key});

  @override
  State<SecureDriveScreen> createState() => _SecureDriveScreenState();
}

class _SecureDriveScreenState extends State<SecureDriveScreen> {
  final _code = TextEditingController();
  String _kind = 'paper_form';
  bool _loading = false;
  bool _busy = false;
  String? _error;
  String? _loadedCode;
  List<SecureFile> _files = [];

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final code = _code.text.trim().toUpperCase();
    if (!SecureDriveService.isValidCode(code)) {
      setState(() => _error = 'Enter the applicant code, like M-001.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = await SecureDriveService.list(code);
      setState(() {
        _files = files;
        _loadedCode = code;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Could not open the secure drive. Sign in as an admin and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _add() async {
    final code = _loadedCode;
    if (code == null) return;
    final result = await FilePicker.platform.pickFiles(withData: true, type: FileType.any);
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.single;
    final bytes = picked.bytes;
    if (bytes == null) {
      _snack('Could not read that file.');
      return;
    }
    setState(() => _busy = true);
    try {
      await SecureDriveService.upload(
        code: code,
        kind: _kind,
        bytes: bytes,
        extension: picked.extension ?? 'bin',
      );
      _snack('Saved to $code.');
      await _load();
    } catch (e) {
      _snack('Upload failed. Check the file and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(SecureFile f) async {
    try {
      final url = await SecureDriveService.openUrl(f.path);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      _snack('Could not open that file.');
    }
  }

  Future<void> _delete(SecureFile f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this file?'),
        content: Text('${SecureDriveService.kinds[f.kind] ?? f.kind} for ${_loadedCode ?? ''}. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SecureDriveService.delete(f.path);
      await _load();
    } catch (e) {
      _snack('Could not delete that file.');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = MentorApplicationService.isSignedIn;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Secure Drive'),
        backgroundColor: _orange,
        foregroundColor: Colors.white,
      ),
      body: !signedIn
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Sign in as an admin from SheBelongs Applications first.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Paper originals, signed consent forms and reference letters go here. '
                  'Use the applicant code only. Do not type names into file names.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _code,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Applicant code (M-001)'),
                        onSubmitted: (_) => _load(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: _orange, foregroundColor: Colors.white),
                      onPressed: _loading ? null : _load,
                      child: const Text('Open'),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                if (_loadedCode != null) ...[
                  const Divider(height: 32),
                  Text('Files for $_loadedCode', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _kind,
                    decoration: const InputDecoration(labelText: 'Kind of file'),
                    items: SecureDriveService.kinds.entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(),
                    onChanged: (v) => setState(() => _kind = v ?? _kind),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _orange, foregroundColor: Colors.white),
                    onPressed: _busy ? null : _add,
                    icon: const Icon(Icons.upload_file),
                    label: Text(_busy ? 'Saving...' : 'Add file'),
                  ),
                  const SizedBox(height: 12),
                  if (_files.isEmpty)
                    const Text('No files yet.')
                  else
                    ..._files.map(
                      (f) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: Text(SecureDriveService.kinds[f.kind] ?? f.kind),
                          subtitle: Text(_date(f.uploadedAt)),
                          onTap: () => _open(f),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Delete',
                            onPressed: () => _delete(f),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
