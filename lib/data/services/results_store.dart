import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/copy_result.dart';

class ResultsStore {
    Future<String> savePhoto(String id, String sourcePath) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/qcm_photos');
    if (!await dir.exists()) await dir.create(recursive: true);
    final dest = '${dir.path}/$id.jpg';
    await File(sourcePath).copy(dest);
    return dest;
  }
  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/qcm_results.json');
  }

  Future<List<CopyResult>> loadAll() async {
    final f = await _file();
    if (!await f.exists()) return [];
    try {
      final list = jsonDecode(await f.readAsString()) as List;
      final out = [
        for (final e in list) CopyResult.fromJson(e as Map<String, dynamic>)
      ];
      out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeAll(List<CopyResult> all) async {
    final f = await _file();
    await f.writeAsString(jsonEncode([for (final r in all) r.toJson()]));
  }

  Future<void> add(CopyResult r) async {
    final all = await loadAll();
    all.add(r);
    await _writeAll(all);
  }

    Future<void> delete(String id) async {
    final all = await loadAll();
    for (final r in all.where((r) => r.id == id)) {
      final p = r.imagePath;
      if (p != null) {
        final f = File(p);
        if (await f.exists()) await f.delete();
      }
    }
    all.removeWhere((r) => r.id == id);
    await _writeAll(all);
  }
}