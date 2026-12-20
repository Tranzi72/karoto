import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../db/database.dart';
import '../logic/backup.dart';
import '../models.dart';
import '../notifications.dart';
import '../strings.dart';
import '../theme.dart';
import '../widgets/ingredient_picker.dart';
import '../widgets/karoto_dialog.dart';

class SettingsScreen extends StatefulWidget {
  final Color accent;
  final String background;
  final ValueChanged<Color> onAccentChanged;
  final ValueChanged<String> onBackgroundChanged;

  const SettingsScreen({
    super.key,
    required this.accent,
    required this.background,
    required this.onAccentChanged,
    required this.onBackgroundChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _db = AppDatabase.instance;
  List<Ingredient> _ingredients = [];
  List<Tool> _tools = [];
  List<DishType> _types = [];
  bool _loading = true;
  bool? _notificationsEnabled;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await _db.ingredients();
    final t = await _db.tools();
    final d = await _db.dishTypes();
    final notif = await Notifications.areEnabled();
    if (!mounted) return;
    setState(() {
      _ingredients = i;
      _tools = t;
      _types = d;
      _notificationsEnabled = notif;
      _loading = false;
    });
  }

  /// Просит разрешение и перечитывает статус.
  Future<void> _requestNotifications() async {
    await Notifications.requestPermission();
    final enabled = await Notifications.areEnabled();
    if (!mounted) return;
    setState(() => _notificationsEnabled = enabled);
    if (enabled) {
      final items = await _db.fridgeItems();
      final ingredients = await _db.ingredients();
      await Notifications.reschedule(items, {
        for (final i in ingredients) i.id!: i,
      });
    }
  }

  Future<void> _addIngredient() async {
    final nameController = TextEditingController();
    var unit = 'g';
    var affordability = 5.0;
    String? error;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => KarotoDialog(
          title: S.newIngredient,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(S.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  setLocal(() => error = S.required);
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text(S.save),
            ),
          ],
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: S.name),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('${S.unit}: '),
                    const SizedBox(width: 12),
                    DropdownButton<String>(
                      value: unit,
                      items: unitOptions.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setLocal(() => unit = v ?? unit),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  '${S.affordability}: ${affordability.round()}',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                Slider(
                  value: affordability,
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: affordability.round().toString(),
                  onChanged: (v) => setLocal(() => affordability = v),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    if (ok != true) return;
    final name = nameController.text.trim();
    if (name.isEmpty) return;
    try {
      await _db.insertIngredient(
        Ingredient(
          name: name,
          unit: unit,
          affordability: affordability.round(),
          isCustom: true,
        ),
      );
    } catch (_) {
      _snack('Такой ингредиент уже есть');
    }
    await _load();
  }

  Future<void> _addNamed({
    required String title,
    required Future<int> Function(String) insert,
  }) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: title,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(S.save),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: S.name),
          ),
        ),
      ),
    );
    if (ok != true) return;
    final name = controller.text.trim();
    if (name.isEmpty) return;
    try {
      await insert(name);
    } catch (_) {
      _snack('Такая запись уже есть');
    }
    await _load();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // ---------- Экспорт ----------

  Future<void> _export() async {
    final kind = await showDialog<BackupKind>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: S.exportData,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(S.cancel),
          ),
        ],
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            _choiceTile(
              ctx,
              icon: Icons.person_outline,
              title: S.exportUserContent,
              subtitle: S.exportUserHint,
              onTap: () => Navigator.of(ctx).pop(BackupKind.userContent),
            ),
            _choiceTile(
              ctx,
              icon: Icons.inventory_2_outlined,
              title: S.exportFull,
              subtitle: S.exportFullHint,
              onTap: () => Navigator.of(ctx).pop(BackupKind.full),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;

    try {
      final backup = Backup(_db);
      final json = await backup.export(kind);
      final uri = await FilePicker.saveFile(
        fileName: Backup.fileNameFor(kind),
        bytes: utf8.encode(json),
        mimeType: 'application/json',
        dialogTitle: S.exportData,
      );
      if (uri == null) return; // пользователь отменил
      _snack(S.exportDone);
    } catch (e) {
      _snack('${S.exportFailed}: $e');
    }
  }

  // ---------- Импорт ----------

  Future<void> _import() async {
    final kind = await showDialog<BackupKind>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: S.importData,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(S.cancel),
          ),
        ],
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            _choiceTile(
              ctx,
              icon: Icons.playlist_add,
              title: S.importUserContent,
              subtitle: S.importUserHint,
              onTap: () => Navigator.of(ctx).pop(BackupKind.userContent),
            ),
            _choiceTile(
              ctx,
              icon: Icons.restore,
              title: S.importFull,
              subtitle: S.importFullHint,
              onTap: () => Navigator.of(ctx).pop(BackupKind.full),
            ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;

    // Полный импорт затирает данные — предупреждаем до выбора файла.
    if (kind == BackupKind.full) {
      final ok = await _confirm(
        title: S.importFull,
        message: S.importFullWarning,
        confirmLabel: S.importFull,
      );
      if (ok != true) return;
    }

    List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        dialogTitle: S.importData,
      );
    } catch (e) {
      _snack('${S.importFailed}: $e');
      return;
    }
    if (files.isEmpty) return;

    try {
      final bytes = await files.first.readAsBytes();
      final raw = utf8.decode(bytes);
      final backup = Backup(_db);
      final payload = backup.parse(raw, kind);

      final summary = kind == BackupKind.full
          ? await backup.importFull(payload)
          : await backup.importAdditive(payload);

      await _afterDataChange();
      if (!mounted) return;
      await _showImportSummary(summary);
    } on BackupException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('${S.importFailed}: $e');
    }
  }

  // ---------- Удаление ----------

  Future<void> _deleteAll() async {
    final ok = await _confirm(
      title: S.deleteData,
      message: S.deleteWarning,
      confirmLabel: S.deleteConfirm,
    );
    if (ok != true) return;

    await _db.clearUserData();
    await _afterDataChange();
    if (!mounted) return;
    _snack(S.deleteDone);
  }

  /// Перечитывает экран и подтягивает тему с уведомлениями после
  /// импорта или удаления.
  Future<void> _afterDataChange() async {
    await _load();
    final accent = await _db.getSetting(KarotoTheme.accentKey);
    final background = await _db.getSetting(KarotoTheme.backgroundKey);
    if (accent != null) {
      widget.onAccentChanged(Color(int.parse(accent)));
    }
    if (background != null) {
      widget.onBackgroundChanged(background);
    }
    final items = await _db.fridgeItems();
    final ingredients = await _db.ingredients();
    await Notifications.reschedule(items, {
      for (final i in ingredients) i.id!: i,
    });
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: title,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text(message),
        ),
      ),
    );
  }

  Future<void> _showImportSummary(ImportSummary summary) async {
    final rows = <String>[];
    if (summary.ingredients > 0) {
      rows.add('${S.addedIngredients}: ${summary.ingredients}');
    }
    if (summary.tools > 0) rows.add('${S.addedTools}: ${summary.tools}');
    if (summary.dishTypes > 0) {
      rows.add('${S.addedTypes}: ${summary.dishTypes}');
    }
    if (summary.recipes > 0) rows.add('${S.addedRecipes}: ${summary.recipes}');
    if (summary.fridgeItems > 0) {
      rows.add('${S.addedFridge}: ${summary.fridgeItems}');
    }
    if (summary.ownedTools > 0) {
      rows.add('${S.addedOwnedTools}: ${summary.ownedTools}');
    }
    if (summary.settingsApplied) rows.add(S.settingsRestored);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => KarotoDialog(
        title: S.importDone,
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(S.ok),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: rows.isEmpty
              ? const Text(S.importNothingNew)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final row in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('• $row'),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _choiceTile(
    BuildContext ctx, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final customIngredients = _ingredients.where((i) => i.isCustom).toList();
    final customTools = _tools.where((t) => t.isCustom).toList();
    final customTypes = _types.where((t) => t.isCustom).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        _section(S.accentColor),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in _accentChoices)
              GestureDetector(
                onTap: () => widget.onAccentChanged(c),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.accent.toARGB32() == c.toARGB32()
                          ? Colors.black
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _section(S.background),
        Wrap(
          spacing: 8,
          children: [
            for (final entry in KarotoTheme.backgroundStyles.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: widget.background == entry.key,
                onSelected: (_) => widget.onBackgroundChanged(entry.key),
              ),
          ],
        ),
        const SizedBox(height: 24),
        _section(S.customIngredients),
        for (final i in customIngredients)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(i.name),
            subtitle: Text(
              '${unitLabel(i.unit)} · ${S.affordability} ${i.affordability}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteIngredient(i.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: _addIngredient,
          icon: const Icon(Icons.add),
          label: const Text(S.newIngredient),
        ),
        const SizedBox(height: 16),
        _section(S.customTools),
        for (final t in customTools)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteTool(t.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: () => _addNamed(
            title: S.newTool,
            insert: (name) => _db.insertTool(Tool(name: name, isCustom: true)),
          ),
          icon: const Icon(Icons.add),
          label: const Text(S.newTool),
        ),
        const SizedBox(height: 16),
        _section(S.customTypes),
        for (final t in customTypes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.name),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await _db.deleteDishType(t.id!);
                await _load();
              },
            ),
          ),
        TextButton.icon(
          onPressed: () => _addNamed(
            title: S.newType,
            insert: (name) =>
                _db.insertDishType(DishType(name: name, isCustom: true)),
          ),
          icon: const Icon(Icons.add),
          label: const Text(S.newType),
        ),
        const SizedBox(height: 24),
        _section(S.notifications),
        Text(S.notificationsHint, style: Theme.of(context).textTheme.bodySmall),
        if (_notificationsEnabled == false) ...[
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.notifications_off_outlined,
              color: Theme.of(context).colorScheme.error,
            ),
            title: const Text(S.notificationsBlocked),
            subtitle: const Text(S.notificationsBlockedHint),
            trailing: TextButton(
              onPressed: _requestNotifications,
              child: const Text(S.notificationsAllow),
            ),
          ),
        ] else if (_notificationsEnabled == true) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                S.notificationsEnabled,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        _section(S.dataSection),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.upload_file_outlined),
          title: const Text(S.exportData),
          onTap: _export,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.download_outlined),
          title: const Text(S.importData),
          onTap: _import,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            Icons.delete_forever_outlined,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(
            S.deleteData,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          onTap: _deleteAll,
        ),
        const SizedBox(height: 24),
        _section(S.about),
        Text(S.aboutText, style: Theme.of(context).textTheme.bodySmall),
        if (Notifications.diagnosticsEnabled)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Диагностика уведомлений'),
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => const _NotificationDiagnosticsScreen(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  static const _accentChoices = <Color>[
    KarotoTheme.deepSeaBlue,
    Color(0xFF2E7D32),
    Color(0xFF6A1B9A),
    Color(0xFFB71C1C),
    Color(0xFF37474F),
    Color(0xFF00695C),
    Color(0xFFEF6C00),
  ];
}

class _NotificationDiagnosticsScreen extends StatefulWidget {
  const _NotificationDiagnosticsScreen();

  @override
  State<_NotificationDiagnosticsScreen> createState() =>
      _NotificationDiagnosticsState();
}

class _NotificationDiagnosticsState
    extends State<_NotificationDiagnosticsScreen> {
  bool _busy = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _run(Future<String> Function() action) async {
    setState(() => _busy = true);
    String status;
    try {
      status = await action();
    } catch (_) {
      status =
          'Не удалось выполнить проверку. Проверьте разрешение на уведомления.';
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _busy = false;
    });
  }

  Future<void> _check() => _run(
    () async => await Notifications.expiryDiagnosticPending()
        ? 'Тестовое уведомление ещё в очереди Android.'
        : 'В очереди нет тестового уведомления. Если тест запущен, проверьте шторку уведомлений.',
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Диагностика уведомлений')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Запустите тест, затем сразу откройте холодильник. '
          'Вернитесь сюда, чтобы проверить очередь. Android может показать '
          'тестовое уведомление позже чем через 30 секунд.',
        ),
        const SizedBox(height: 12),
        Text(_status),
        FilledButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                  await Notifications.startExpiryDiagnostic();
                  return 'Тест запущен. Откройте холодильник сейчас.';
                }),
          child: const Text('Проверить просроченное уведомление'),
        ),
        TextButton(
          onPressed: _busy ? null : _check,
          child: const Text('Проверить очередь'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                  await Notifications.cancelExpiryDiagnostic();
                  return 'Тест отменён.';
                }),
          child: const Text('Отменить тест'),
        ),
      ],
    ),
  );
}
