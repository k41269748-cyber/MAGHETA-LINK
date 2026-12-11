import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

void main() => runApp(const MaghetaApp());

const bg = Color(0xFF0B1018);
const panel = Color(0xFF141D2A);
const panel2 = Color(0xFF1B2737);
const accent = Color(0xFF42A5F5);
const muted = Color(0xFF91A2B8);

class MaghetaApp extends StatelessWidget {
  const MaghetaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MAGHETA LINK',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent, brightness: Brightness.dark,
          surface: panel,
        ),
        useMaterial3: true,
        inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: panel2,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
        ),
      ),
      home: const GraphHome(),
    );
  }
}

class GraphNode {
  GraphNode({
    required this.id, required this.title, required this.kind,
    required this.x, required this.y, this.note = '',
  });
  final String id;
  String title;
  String kind;
  double x, y;
  String note;

  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'kind': kind,
    'x': x, 'y': y, 'note': note,
  };

  factory GraphNode.fromJson(Map<String, dynamic> j) => GraphNode(
    id: j['id'], title: j['title'], kind: j['kind'],
    x: (j['x'] as num).toDouble(), y: (j['y'] as num).toDouble(),
    note: j['note'] ?? '',
  );
}

class GraphEdge {
  GraphEdge(this.from, this.to);
  final String from, to;
  Map<String, dynamic> toJson() => {'from': from, 'to': to};
  factory GraphEdge.fromJson(Map<String, dynamic> j) =>
      GraphEdge(j['from'], j['to']);
}

const kinds = ['Домен', 'IP-адрес', 'Email', 'Никнейм',
  'Организация', 'Телефон', 'Файл', 'Место', 'Заметка'];

Color kindColor(String kind) {
  switch (kind) {
    case 'Домен': return const Color(0xFF42A5F5);
    case 'IP-адрес': return const Color(0xFF26C6DA);
    case 'Email': return const Color(0xFFAB80FF);
    case 'Никнейм': return const Color(0xFFFFB74D);
    case 'Организация': return const Color(0xFF66BB6A);
    case 'Телефон': return const Color(0xFFEF6C8F);
    case 'Файл': return const Color(0xFFB0BEC5);
    case 'Место': return const Color(0xFFFF8A65);
    default: return const Color(0xFF90A4AE);
  }
}

class GraphHome extends StatefulWidget {
  const GraphHome({super.key});
  @override
  State<GraphHome> createState() => _GraphHomeState();
}

class _GraphHomeState extends State<GraphHome> {
  final List<GraphNode> nodes = [];
  final List<GraphEdge> edges = [];
  final TransformationController transform = TransformationController();
  String? selectedId;
  String? connectFrom;
  bool connecting = false;
  bool saving = false;
  String projectName = 'Новое расследование';
  String status = 'Готово';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  Future<File> _projectFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/magheta_link_project.json');
  }

  Future<void> _save() async {
    setState(() { saving = true; status = 'Сохранение…'; });
    try {
      final file = await _projectFile();
      await file.writeAsString(jsonEncode({
        'version': 1, 'projectName': projectName,
        'nodes': nodes.map((e) => e.toJson()).toList(),
        'edges': edges.map((e) => e.toJson()).toList(),
      }));
      setState(() => status = 'Проект сохранён');
    } catch (e) {
      setState(() => status = 'Ошибка сохранения');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _load() async {
    try {
      final file = await _projectFile();
      if (await file.exists()) {
        final data = jsonDecode(await file.readAsString());
        setState(() {
          projectName = data['projectName'] ?? projectName;
          nodes
            ..clear()
            ..addAll((data['nodes'] as List).map((e) =>
              GraphNode.fromJson(Map<String, dynamic>.from(e))));
          edges
            ..clear()
            ..addAll((data['edges'] as List).map((e) =>
              GraphEdge.fromJson(Map<String, dynamic>.from(e))));
          status = 'Проект загружен';
        });
      }
    } catch (_) {
      setState(() => status = 'Создан новый проект');
    }
  }

  Future<void> _addNode() async {
    final title = TextEditingController();
    final note = TextEditingController();
    String kind = 'Домен';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) =>
        AlertDialog(
          backgroundColor: panel,
          title: const Text('Новый объект'),
          content: SizedBox(width: 380, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: title, autofocus: true,
                decoration: const InputDecoration(labelText: 'Название / значение')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: kind, decoration: const InputDecoration(labelText: 'Тип объекта'),
                items: kinds.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                onChanged: (v) => refresh(() => kind = v ?? kind),
              ),
              const SizedBox(height: 12),
              TextField(controller: note, maxLines: 3,
                decoration: const InputDecoration(labelText: 'Заметка (необязательно)')),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Добавить')),
          ],
        )),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      final n = GraphNode(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title.text.trim(), kind: kind, note: note.text.trim(),
        x: 180 + (nodes.length % 4) * 210.0,
        y: 130 + (nodes.length ~/ 4) * 150.0,
      );
      setState(() { nodes.add(n); selectedId = n.id; status = 'Добавлен объект'; });
      await _save();
    }
    title.dispose(); note.dispose();
  }

  Future<void> _editNode(GraphNode n) async {
    final title = TextEditingController(text: n.title);
    final note = TextEditingController(text: n.note);
    String kind = n.kind;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) =>
        AlertDialog(
          backgroundColor: panel,
          title: const Text('Свойства объекта'),
          content: SizedBox(width: 380, child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Название')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: kind, decoration: const InputDecoration(labelText: 'Тип'),
                items: kinds.map((k) => DropdownMenuItem(value: k, child: Text(k))).toList(),
                onChanged: (v) => refresh(() => kind = v ?? kind),
              ),
              const SizedBox(height: 12),
              TextField(controller: note, maxLines: 4,
                decoration: const InputDecoration(labelText: 'Заметки')),
            ],
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Закрыть')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сохранить')),
          ],
        )),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      setState(() { n.title = title.text.trim(); n.kind = kind; n.note = note.text.trim(); });
      await _save();
    }
    title.dispose(); note.dispose();
  }

  Future<void> _export() async {
    try {
      final data = const JsonEncoder.withIndent('  ').convert({
        'version': 1, 'projectName': projectName,
        'nodes': nodes.map((e) => e.toJson()).toList(),
        'edges': edges.map((e) => e.toJson()).toList(),
      });
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/magheta_link_export.json');
      await file.writeAsString(data);
      if (!mounted) return;
      showDialog(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel, title: const Text('Экспорт готов'),
        content: SelectableText('Файл сохранён:\n${file.path}'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
      ));
    } catch (_) {
      setState(() => status = 'Не удалось экспортировать');
    }
  }


  Future<void> _investigateSelected(GraphNode n) async {
    final kind = n.kind;
    if (kind != 'Домен' && kind != 'IP-адрес') {
      if (!mounted) return;
      showDialog(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Пока нет трансформаций'),
        content: Text('Для типа «$kind» автоматические публичные проверки пока не подключены. Можно добавить заметки и связи вручную.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Понятно'))],
      ));
      return;
    }

    final target = n.title.trim();
    if (target.isEmpty || target.contains(' ') || target.contains('/') ||
        target.contains('@')) {
      setState(() => status = 'Некорректное значение объекта');
      return;
    }

    setState(() => status = 'Проверка публичных источников…');
    final findings = <_Finding>[];
    final errors = <String>[];

    try {
      if (kind == 'Домен') {
        final domain = target.toLowerCase().replaceFirst(RegExp(r'^https?://'), '')
            .split('/').first.split(':').first;
        // DNS-over-HTTPS: public DNS records, no account required.
        final dnsUri = Uri.https('cloudflare-dns.com', '/dns-query', {
          'name': domain, 'type': 'A',
        });
        final dnsResponse = await http.get(dnsUri, headers: {
          'accept': 'application/dns-json',
        }).timeout(const Duration(seconds: 12));
        if (dnsResponse.statusCode == 200) {
          final data = jsonDecode(dnsResponse.body) as Map<String, dynamic>;
          final answers = (data['Answer'] as List?) ?? [];
          for (final item in answers) {
            final row = Map<String, dynamic>.from(item);
            if (row['type'] == 1 && row['data'] != null) {
              findings.add(_Finding('IP-адрес', row['data'].toString(),
                  'A-запись DNS для $domain'));
            }
          }
          if (answers.isEmpty) errors.add('DNS A-записи не найдены.');
        } else {
          errors.add('DNS-over-HTTPS ответил кодом ${dnsResponse.statusCode}.');
        }

        // RDAP domain record via the public rdap.org bootstrap service.
        final rdapUri = Uri.https('rdap.org', '/domain/$domain');
        final rdapResponse = await http.get(rdapUri,
          headers: {'accept': 'application/rdap+json'})
          .timeout(const Duration(seconds: 15));
        if (rdapResponse.statusCode == 200) {
          final rdap = jsonDecode(rdapResponse.body) as Map<String, dynamic>;
          final nameservers = (rdap['nameservers'] as List?) ?? [];
          for (final ns in nameservers) {
            final obj = Map<String, dynamic>.from(ns);
            final name = obj['ldhName']?.toString();
            if (name != null && name.isNotEmpty) {
              findings.add(_Finding('Домен', name.toLowerCase(),
                  'NS-сервер домена $domain'));
            }
          }
          final entities = (rdap['entities'] as List?) ?? [];
          if (entities.isNotEmpty) {
            findings.add(_Finding('Заметка', 'RDAP: сведения доступны',
                'Публичная регистрационная запись найдена. Состав контактных данных зависит от реестра и настроек приватности.'));
          }
        } else {
          errors.add('RDAP не вернул запись (HTTP ${rdapResponse.statusCode}).');
        }
      } else {
        final ip = target;
        final rdapUri = Uri.https('rdap.org', '/ip/$ip');
        final response = await http.get(rdapUri,
          headers: {'accept': 'application/rdap+json'})
          .timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final name = data['name']?.toString();
          final handle = data['handle']?.toString();
          if (name != null && name.isNotEmpty) {
            findings.add(_Finding('Заметка', name, 'Имя сети из публичной RDAP-записи'));
          }
          if (handle != null && handle.isNotEmpty) {
            findings.add(_Finding('Заметка', handle, 'Идентификатор сети из RDAP'));
          }
          final country = data['country']?.toString();
          if (country != null && country.isNotEmpty) {
            findings.add(_Finding('Заметка', country, 'Код страны из RDAP'));
          }
        } else {
          errors.add('RDAP не вернул запись (HTTP ${response.statusCode}).');
        }
      }
    } catch (e) {
      errors.add('Не удалось получить данные: проверьте подключение к интернету и значение объекта.');
    }

    if (!mounted) return;
    var added = 0;
    setState(() {
      for (final f in findings) {
        final existing = nodes.where((x) =>
          x.kind == f.kind && x.title.toLowerCase() == f.value.toLowerCase()).firstOrNull;
        if (existing != null) {
          final already = edges.any((e) =>
            (e.from == n.id && e.to == existing.id) ||
            (e.to == n.id && e.from == existing.id));
          if (!already && existing.id != n.id) edges.add(GraphEdge(n.id, existing.id));
          continue;
        }
        final child = GraphNode(
          id: '${DateTime.now().microsecondsSinceEpoch}_${added}',
          title: f.value,
          kind: f.kind,
          note: f.note,
          x: n.x + 230 + (added % 2) * 35,
          y: n.y + (added ~/ 2) * 105 - 30,
        );
        nodes.add(child);
        edges.add(GraphEdge(n.id, child.id));
        added++;
      }
      status = findings.isEmpty
        ? 'Проверка завершена: новых связей нет'
        : 'Проверка завершена: добавлено $added объектов';
    });
    await _save();

    if (!mounted) return;
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel,
      title: const Text('Результат исследования'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Найдено записей: ${findings.length}. Добавлено новых узлов: $added.'),
          const SizedBox(height: 10),
          if (findings.isNotEmpty) ...[
            const Text('Найденные публичные данные',
              style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
            const SizedBox(height: 6),
            ...findings.map((f) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text('• ${f.kind}: ${f.value}\n  ${f.note}',
                style: const TextStyle(fontSize: 12, color: Color(0xFFD0D9E5))),
            )),
          ],
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Примечания', style: TextStyle(fontWeight: FontWeight.bold)),
            ...errors.map((e) => Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('• $e', style: const TextStyle(fontSize: 12, color: muted)),
            )),
          ],
          const SizedBox(height: 8),
          const Text('Источники: Cloudflare DNS-over-HTTPS и публичный RDAP. Результаты могут быть неполными; отсутствие записи не доказывает отсутствие связи.',
            style: TextStyle(fontSize: 11, color: muted)),
        ],
      ))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
    ));
  }

  void _selectNode(GraphNode n) {
    setState(() {
      if (connecting) {
        if (connectFrom == null) {
          connectFrom = n.id; selectedId = n.id; status = 'Выберите второй объект';
        } else if (connectFrom != n.id) {
          final exists = edges.any((e) =>
            (e.from == connectFrom && e.to == n.id) ||
            (e.to == connectFrom && e.from == n.id));
          if (!exists) edges.add(GraphEdge(connectFrom!, n.id));
          connectFrom = null; connecting = false; selectedId = n.id;
          status = exists ? 'Связь уже существует' : 'Связь создана';
        }
      } else {
        selectedId = n.id;
      }
    });
    if (!connecting) _save();
  }

  void _autoLayout() {
    setState(() {
      final center = Offset(600, 420);
      final radius = math.max(150.0, nodes.length * 22.0);
      for (var i = 0; i < nodes.length; i++) {
        final a = (2 * math.pi * i / math.max(1, nodes.length)) - math.pi / 2;
        nodes[i].x = center.dx + radius * math.cos(a) - 78;
        nodes[i].y = center.dy + radius * math.sin(a) - 35;
      }
      status = 'Граф упорядочен';
    });
    _save();
  }

  void _deleteSelected() {
    if (selectedId == null) return;
    setState(() {
      nodes.removeWhere((n) => n.id == selectedId);
      edges.removeWhere((e) => e.from == selectedId || e.to == selectedId);
      selectedId = null;
      status = 'Объект удалён';
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final selected = nodes.where((n) => n.id == selectedId).firstOrNull;
    return Scaffold(
      body: SafeArea(child: Column(children: [
        _topBar(),
        Expanded(child: Row(children: [
          _leftPanel(),
          Expanded(child: _graphArea()),
          if (selected != null) _rightPanel(selected),
        ])),
        _statusBar(),
      ])),
      floatingActionButton: MediaQuery.of(context).size.width < 700
        ? FloatingActionButton.extended(
          onPressed: _addNode, icon: const Icon(Icons.add), label: const Text('Объект'))
        : null,
    );
  }

  Widget _topBar() => Container(
    height: 62, padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: const BoxDecoration(color: panel,
      border: Border(bottom: BorderSide(color: Color(0xFF263447)))),
    child: Row(children: [
      Container(width: 34, height: 34, alignment: Alignment.center,
        decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(8)),
        child: const Text('M', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22))),
      const SizedBox(width: 10),
      const Text('MAGHETA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.4)),
      const Text(' LINK', style: TextStyle(color: accent, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
      const SizedBox(width: 22),
      Expanded(child: Text(projectName, overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: muted, fontSize: 13))),
      IconButton(tooltip: 'Сохранить', onPressed: saving ? null : _save, icon: const Icon(Icons.save_outlined)),
      IconButton(tooltip: 'Экспорт JSON', onPressed: _export, icon: const Icon(Icons.file_download_outlined)),
      IconButton(tooltip: 'Автораскладка', onPressed: _autoLayout, icon: const Icon(Icons.hub_outlined)),
    ]),
  );

  Widget _leftPanel() => Container(
    width: 190, color: panel,
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('РАБОЧАЯ ОБЛАСТЬ', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _addNode, icon: const Icon(Icons.add, size: 18), label: const Text('Добавить объект')),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => setState(() {
          connecting = !connecting; connectFrom = null;
          status = connecting ? 'Выберите первый объект' : 'Режим связей выключен';
        }),
        icon: Icon(connecting ? Icons.close : Icons.link, size: 18),
        label: Text(connecting ? 'Отменить связь' : 'Создать связь')),
      const SizedBox(height: 20),
      const Text('ТИПЫ ОБЪЕКТОВ', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
      const SizedBox(height: 10),
      ...kinds.map((k) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: kindColor(k), shape: BoxShape.circle)),
          const SizedBox(width: 9),
          Expanded(child: Text(k, style: const TextStyle(fontSize: 12, color: Color(0xFFD0D9E5)))),
        ]),
      )),
      const Spacer(),
      Text('${nodes.length} объектов\n${edges.length} связей',
        style: const TextStyle(color: muted, fontSize: 11, height: 1.6)),
    ]),
  );

  Widget _graphArea() => Container(
    color: const Color(0xFF0D1420),
    child: Stack(children: [
      Positioned.fill(child: CustomPaint(painter: GridPainter())),
      Positioned.fill(child: InteractiveViewer(
        transformationController: transform,
        constrained: false,
        minScale: 0.25, maxScale: 2.5,
        boundaryMargin: const EdgeInsets.all(1000),
        child: SizedBox(width: 1600, height: 1100,
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: EdgePainter(nodes, edges))),
            ...nodes.map((n) => Positioned(
              left: n.x, top: n.y,
              child: GestureDetector(
                onTap: () => _selectNode(n),
                onDoubleTap: () => _editNode(n),
                onPanUpdate: (d) => setState(() {
                  n.x += d.delta.dx; n.y += d.delta.dy;
                }),
                onPanEnd: (_) => _save(),
                child: _nodeCard(n),
              ),
            )),
          ]),
        ),
      )),
      if (nodes.isEmpty)
        const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.hub_outlined, size: 48, color: Color(0xFF40536A)),
          SizedBox(height: 12),
          Text('Рабочая область графа', style: TextStyle(color: Color(0xFFB5C4D7), fontSize: 16)),
          SizedBox(height: 6),
          Text('Добавьте объект, затем создайте связи между узлами',
            style: TextStyle(color: muted, fontSize: 12)),
        ])),
      Positioned(right: 12, bottom: 12, child: DecoratedBox(
        decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          IconButton(tooltip: 'Приблизить', onPressed: () =>
            transform.value = transform.value.clone()..scale(1.2), icon: const Icon(Icons.add)),
          IconButton(tooltip: 'Отдалить', onPressed: () =>
            transform.value = transform.value.clone()..scale(0.8), icon: const Icon(Icons.remove)),
          IconButton(tooltip: 'Сбросить вид', onPressed: () => transform.value = Matrix4.identity(),
            icon: const Icon(Icons.center_focus_strong)),
        ]),
      )),
    ]),
  );

  Widget _nodeCard(GraphNode n) {
    final isSelected = selectedId == n.id;
    final c = kindColor(n.kind);
    return Container(
      width: 156, padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF192638),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isSelected ? Colors.white : c,
          width: isSelected ? 2 : 1.3),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.25), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(n.kind, style: const TextStyle(fontSize: 10, color: muted)),
        ])),
      ]),
    );
  }

  Widget _rightPanel(GraphNode n) => Container(
    width: 245, color: panel, padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('СВОЙСТВА', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1))),
        IconButton(onPressed: _deleteSelected, tooltip: 'Удалить объект',
          icon: const Icon(Icons.delete_outline, color: Color(0xFFE57373))),
      ]),
      const SizedBox(height: 12),
      Container(width: 12, height: 12, decoration: BoxDecoration(color: kindColor(n.kind), shape: BoxShape.circle)),
      const SizedBox(height: 12),
      Text(n.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 5),
      Text(n.kind, style: const TextStyle(color: muted, fontSize: 12)),
      const SizedBox(height: 20),
      const Text('ЗАМЕТКИ', style: TextStyle(color: muted, fontSize: 10, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(n.note.isEmpty ? 'Нет заметок. Дважды нажмите на узел, чтобы добавить.' : n.note,
        style: const TextStyle(fontSize: 12, height: 1.5)),
      const Spacer(),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: () => _investigateSelected(n),
        icon: const Icon(Icons.travel_explore, size: 17),
        label: const Text('Исследовать'))),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: () => _editNode(n), icon: const Icon(Icons.edit_outlined, size: 16),
        label: const Text('Изменить объект'))),
    ]),
  );

  Widget _statusBar() => Container(
    height: 28, padding: const EdgeInsets.symmetric(horizontal: 12),
    color: panel, child: Row(children: [
      const Icon(Icons.circle, size: 7, color: Color(0xFF66BB6A)),
      const SizedBox(width: 8),
      Text(status, style: const TextStyle(color: muted, fontSize: 10)),
      const Spacer(),
      Text(connecting ? 'РЕЖИМ СОЗДАНИЯ СВЯЗЕЙ' : 'ЛОКАЛЬНЫЙ ПРОЕКТ',
        style: const TextStyle(color: muted, fontSize: 9, letterSpacing: .7)),
    ]),
  );
}

class _Finding {
  const _Finding(this.kind, this.value, this.note);
  final String kind;
  final String value;
  final String note;
}

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFF1B2939)..strokeWidth = 0.6;
    for (double x = 0; x < size.width; x += 28) {
      for (double y = 0; y < size.height; y += 28) {
        canvas.drawCircle(Offset(x, y), 1, p);
      }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class EdgePainter extends CustomPainter {
  EdgePainter(this.nodes, this.edges);
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;

  @override
  void paint(Canvas canvas, Size size) {
    final byId = {for (final n in nodes) n.id: n};
    final line = Paint()..color = const Color(0xFF4D83B5)
      ..strokeWidth = 1.8..style = PaintingStyle.stroke;
    final dot = Paint()..color = const Color(0xFF8FC8F5);
    for (final e in edges) {
      final a = byId[e.from], b = byId[e.to];
      if (a == null || b == null) continue;
      final p1 = Offset(a.x + 78, a.y + 25);
      final p2 = Offset(b.x + 78, b.y + 25);
      canvas.drawLine(p1, p2, line);
      canvas.drawCircle(p1, 3, dot);
      canvas.drawCircle(p2, 3, dot);
    }
  }
  @override
  bool shouldRepaint(covariant EdgePainter old) => true;
}

extension FirstOrNullExt<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
