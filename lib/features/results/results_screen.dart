import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../data/models/copy_result.dart';
import '../../data/services/csv_export_service.dart';
import '../../data/services/results_store.dart';

bool _hasPhoto(CopyResult r) =>
    r.imagePath != null && File(r.imagePath!).existsSync();

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  final _store = ResultsStore();
  List<CopyResult> _all = [];
  bool _loading = true;
  String? _exam; // null = tous
  String? _version;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await _store.loadAll();
    if (!mounted) return;
    setState(() {
      _all = all;
      _loading = false;
    });
  }

  List<CopyResult> get _filtered => _all
      .where((r) =>
          (_exam == null || r.examTitle == _exam) &&
          (_version == null || r.versionLabel == _version))
      .toList();

  Future<void> _export() async {
    final list = _filtered;
    if (list.isEmpty) return;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/resultats_qcm.csv');
    await file.writeAsString(CsvExportService.buildResults(list));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Résultats QCM'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exams = _all.map((r) => r.examTitle).toSet().toList()..sort();
    final versions = _all.map((r) => r.versionLabel).toSet().toList()..sort();
    final list = _filtered;
    final avg = list.isEmpty
        ? 0.0
        : list.map((r) => r.score20).reduce((a, b) => a + b) / list.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Résultats'),
        actions: [
          IconButton(
            tooltip: 'Exporter CSV',
            onPressed: list.isEmpty ? null : _export,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _all.isEmpty
              ? const Center(child: Text('Aucune copie enregistrée'))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Expanded(
                          child: DropdownButtonFormField<String?>(
                            value: _exam,
                            isExpanded: true,
                            decoration: const InputDecoration(
                                labelText: 'Examen',
                                border: OutlineInputBorder()),
                            items: [
                              const DropdownMenuItem(
                                  value: null, child: Text('Tous')),
                              for (final e in exams)
                                DropdownMenuItem(
                                    value: e,
                                    child: Text(e,
                                        overflow: TextOverflow.ellipsis)),
                            ],
                            onChanged: (v) => setState(() => _exam = v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 110,
                          child: DropdownButtonFormField<String?>(
                            value: _version,
                            decoration: const InputDecoration(
                                labelText: 'Version',
                                border: OutlineInputBorder()),
                            items: [
                              const DropdownMenuItem(
                                  value: null, child: Text('Toutes')),
                              for (final v in versions)
                                DropdownMenuItem(value: v, child: Text(v)),
                            ],
                            onChanged: (v) => setState(() => _version = v),
                          ),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                            '${list.length} copie(s)  |  moyenne ${avg.toStringAsFixed(2)} / 20'),
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final r = list[i];
                          return ListTile(
                            leading: _hasPhoto(r)
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.file(
                                      File(r.imagePath!),
                                      width: 44,
                                      height: 44,
                                      fit: BoxFit.cover,
                                      cacheWidth: 120,
                                    ),
                                  )
                                : const SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(Icons.edit_note, size: 32),
                                  ),
                            title: Text(r.fullName),
                            subtitle: Text(
                                '${r.examTitle}  |  Version ${r.versionLabel}  |  ${r.group}'),
                            trailing: Text(r.score20.toStringAsFixed(2),
                                style:
                                    Theme.of(context).textTheme.titleMedium),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        CopyDetailScreen(result: r)),
                              );
                              _load();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

class CopyDetailScreen extends StatelessWidget {
  final CopyResult result;
  const CopyDetailScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = result;
    return Scaffold(
      appBar: AppBar(
        title: Text(r.fullName),
        actions: [
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Supprimer cette copie ?'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Annuler')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Supprimer')),
                  ],
                ),
              );
              if (ok == true) {
                await ResultsStore().delete(r.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${r.score20.toStringAsFixed(2)} / 20',
              style: theme.textTheme.displaySmall),
          Text('${r.correctCount} bonne(s) réponse(s) sur ${r.total}'),
          Text('${r.examTitle}  |  Version ${r.versionLabel}'),
          if (r.group.isNotEmpty) Text('Groupe : ${r.group}'),
          if (_hasPhoto(r)) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => _PhotoViewer(path: r.imagePath!)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(r.imagePath!),
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const Text('Touchez la photo pour l\'agrandir',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
          const Divider(height: 24),
          for (var i = 0; i < r.total; i++) _row(i),
        ],
      ),
    );
  }

  Widget _row(int i) {
    final m = result.marked[i];
    final e = result.expected[i];
    final ok = m.length == e.length && m.every(e.contains);
    final blank = m.isEmpty;
    return ListTile(
      dense: true,
      leading: Icon(
        blank
            ? Icons.remove_circle_outline
            : ok
                ? Icons.check_circle
                : Icons.cancel,
        color: blank
            ? Colors.grey
            : ok
                ? Colors.green.shade700
                : Colors.red.shade700,
      ),
      title: Text('Question ${i + 1}'),
      subtitle: Text(
          'Réponse : ${blank ? "aucune" : m.join(" + ")}   |   Attendu : ${e.join(" + ")}'),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  final String path;
  const _PhotoViewer({required this.path});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Photo de la copie')),
      body: Center(
        child: InteractiveViewer(
          maxScale: 6,
          child: Image.file(File(path)),
        ),
      ),
    );
  }
}