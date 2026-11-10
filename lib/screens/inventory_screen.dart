import 'package:flutter/material.dart';

import '../db/database.dart';
import '../models.dart';
import '../strings.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _db = AppDatabase.instance;
  List<Tool> _tools = [];
  Set<int> _owned = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final tools = await _db.tools();
    final owned = await _db.ownedTools();
    if (!mounted) return;
    setState(() {
      _tools = tools;
      _owned = owned;
      _loading = false;
    });
  }

  Future<void> _toggle(Tool tool, bool value) async {
    await _db.setToolOwned(tool.id!, value);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            S.inventoryEmpty,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: _tools.length,
            itemBuilder: (context, i) {
              final tool = _tools[i];
              return CheckboxListTile(
                title: Text(tool.name),
                value: _owned.contains(tool.id),
                onChanged: (v) => _toggle(tool, v ?? false),
              );
            },
          ),
        ),
      ],
    );
  }
}
