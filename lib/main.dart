import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'db/database.dart';
import 'notifications.dart';
import 'screens/fridge_screen.dart';
import 'screens/inventory_screen.dart';
import 'screens/recipe_db_screen.dart';
import 'screens/custom_recipes_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'strings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KarotoApp());
  // Инициализация уведомлений не должна задерживать первый кадр: раньше
  // main() ждал её, и любая ошибка плагина оставляла белый экран вместо UI.
  unawaited(_initNotifications());
}

Future<void> _initNotifications() async {
  await Notifications.init();
  try {
    final db = AppDatabase.instance;
    final items = await db.fridgeItems();
    final ingredients = await db.ingredients();
    await Notifications.reschedule(
      items,
      {for (final i in ingredients) i.id!: i},
    );
  } catch (_) {
    // Напоминания — не повод не открыть приложение.
  }
}

class KarotoApp extends StatefulWidget {
  const KarotoApp({super.key});

  @override
  State<KarotoApp> createState() => _KarotoAppState();
}

class _KarotoAppState extends State<KarotoApp> {
  Color _accent = KarotoTheme.deepSeaBlue;
  String _background = 'white';

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final db = AppDatabase.instance;
    final accent = await db.getSetting(KarotoTheme.accentKey);
    final bg = await db.getSetting(KarotoTheme.backgroundKey);
    if (!mounted) return;
    setState(() {
      if (accent != null) {
        _accent = Color(int.parse(accent));
      }
      if (bg != null) _background = bg;
    });
  }

  void _setAccent(Color c) {
    setState(() => _accent = c);
    AppDatabase.instance.setSetting(KarotoTheme.accentKey, c.toARGB32().toString());
  }

  void _setBackground(String b) {
    setState(() => _background = b);
    AppDatabase.instance.setSetting(KarotoTheme.backgroundKey, b);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      theme: KarotoTheme.build(accent: _accent, background: _background),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeShell(
        accent: _accent,
        background: _background,
        onAccentChanged: _setAccent,
        onBackgroundChanged: _setBackground,
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  final Color accent;
  final String background;
  final ValueChanged<Color> onAccentChanged;
  final ValueChanged<String> onBackgroundChanged;

  const HomeShell({
    super.key,
    required this.accent,
    required this.background,
    required this.onAccentChanged,
    required this.onBackgroundChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;

  static const _titles = [
    S.customRecipes,
    S.fridge,
    S.inventory,
    S.recipeDb,
    S.search,
    S.settings,
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      const CustomRecipesScreen(),
      const FridgeScreen(),
      const InventoryScreen(),
      const RecipeDbScreen(),
      const SearchScreen(),
      SettingsScreen(
        accent: widget.accent,
        background: widget.background,
        onAccentChanged: widget.onAccentChanged,
        onBackgroundChanged: widget.onBackgroundChanged,
      ),
    ];

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: Text(_titles[_index]),
        automaticallyImplyLeading: false,
      ),
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          Positioned.fill(child: pages[_index]),
          Positioned(
            left: 16,
            bottom: 16,
            child: SafeArea(
              child: FilledButton.icon(
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                icon: const Icon(Icons.menu, size: 20),
                label: const Text(S.menu),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    final width = MediaQuery.of(context).size.width * 0.75;
    return Drawer(
      width: width,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: const Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  S.appName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < _titles.length; i++)
              ListTile(
                leading: Icon(_iconFor(i)),
                title: Text(_titles[i]),
                selected: i == _index,
                onTap: () {
                  setState(() => _index = i);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(int i) => switch (i) {
        0 => Icons.book_outlined,
        1 => Icons.kitchen_outlined,
        2 => Icons.handyman_outlined,
        3 => Icons.library_books_outlined,
        4 => Icons.search,
        _ => Icons.settings_outlined,
      };
}
