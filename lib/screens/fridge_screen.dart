import 'package:flutter/material.dart';

import '../db/database.dart';
import '../logic/units.dart';
import '../models.dart';
import '../notifications.dart';
import '../strings.dart';
import '../widgets/ingredient_picker.dart';

class FridgeScreen extends StatefulWidget {
  const FridgeScreen({super.key});

  @override
  State<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends State<FridgeScreen> {
  final _db = AppDatabase.instance;
  List<FridgeItem> _items = [];
  List<Ingredient> _ingredients = [];
  Map<int, Ingredient> _byId = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _db.fridgeItems();
    final ingredients = await _db.ingredients();
    if (!mounted) return;
    setState(() {
      _items = items;
      _ingredients = ingredients;
      _byId = {for (final i in ingredients) i.id!: i};
      _loading = false;
    });
    await Notifications.reschedule(items, _byId);
  }

  Future<void> _add() async {
    final picked = await showDialog<Ingredient>(
      context: context,
      builder: (_) => IngredientPicker(ingredients: _ingredients),
    );
    if (picked == null || !mounted) return;

    final qtyController = TextEditingController(text: '1');
    var unit = picked.unit;
    DateTime? expires;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(picked.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyController,
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      decoration: const InputDecoration(
                        labelText: S.amountShort,
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<String>(
                    value: unit,
                    items: unitOptions.entries
                        .map((e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ))
                        .toList(),
                    onChanged: (v) => setLocal(() => unit = v ?? unit),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(expires == null
                        ? S.noExpiry
                        : '${S.expiresOn}: ${_fmtDate(expires!)}'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.now().add(const Duration(days: 7)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (picked != null) setLocal(() => expires = picked);
                    },
                    child: const Text(S.expiry),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                S.duplicateAllowed,
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(S.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(S.add),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final qty = double.tryParse(qtyController.text.replaceAll(',', '.'));
    if (qty == null || qty <= 0) return;

    await _db.addFridgeItem(FridgeItem(
      ingredientId: picked.id!,
      // Храним в базовых единицах: 1 кг -> 1000 г, 1 л -> 1000 мл.
      qty: toBase(qty, unit),
      unit: baseUnit(unit),
      expiresOn: expires,
      addedOn: DateTime.now(),
    ));
    await _load();
  }

  Future<void> _delete(FridgeItem item) async {
    await _db.deleteFridgeItem(item.id!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return _EmptyState(
        text: S.fridgeEmpty,
        actionLabel: S.addProduct,
        onAction: _add,
      );
    }

    return Stack(
      children: [
        ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: _items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final item = _items[i];
            final ing = _byId[item.ingredientId];
            return ListTile(
              title: Text(ing?.name ?? '—'),
              subtitle: Text(
                [
                  formatQty(item.qty, item.unit),
                  if (item.expiresOn != null)
                    '${S.expiresOn}: ${_fmtDate(item.expiresOn!)}'
                  else
                    S.noExpiry,
                ].join(' · '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.isExpiringSoon)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: item.isExpired
                            ? Colors.red.withValues(alpha: 0.15)
                            : Colors.orange.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.isExpired
                            ? 'Просрочен'
                            : '${item.daysLeft} д',
                        style: TextStyle(
                          fontSize: 12,
                          color: item.isExpired
                              ? Colors.red.shade800
                              : Colors.orange.shade900,
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(item),
                  ),
                ],
              ),
            );
          },
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: SafeArea(
            child: FloatingActionButton(
              onPressed: _add,
              child: const Icon(Icons.add),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyState({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year % 100}';

