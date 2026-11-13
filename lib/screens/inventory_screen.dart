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
  final _searchController = TextEditingController();
  List<Tool> _tools = [];
  Set<int> _owned = {};
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

    final query = _query.trim().toLowerCase();
    final visible = query.isEmpty
        ? _tools
        : _tools
            .where((t) => t.name.toLowerCase().contains(query))
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                S.inventoryEmpty,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: S.searchTool,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(S.nothingFound),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: visible.length,
                  itemBuilder: (context, i) {
                    final tool = visible[i];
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
