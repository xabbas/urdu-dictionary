import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'browse_tab.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'home_tab.dart';
import 'practice_tab.dart';
import 'profile_tab.dart';
import 'word_detail_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = DictionaryRepository();

  // Open the databases and get today's word and picks ready before the first
  // frame, so the home screen never appears empty. Both are quick once the
  // databases are installed and today's content is cached.
  HomeSnapshot? home;
  try {
    await repository.open();
    home = await repository.getHomeSnapshot(DateTime.now());
  } on Object {
    // The home screen will retry and show the error itself.
  }
  runApp(LafzApp(repository: repository, initialHome: home));
}

class LafzApp extends StatefulWidget {
  const LafzApp({super.key, required this.repository, this.initialHome});

  final DictionaryDataSource repository;
  final HomeSnapshot? initialHome;

  @override
  State<LafzApp> createState() => _LafzAppState();
}

class _LafzAppState extends State<LafzApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lafz',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: lafzTheme(Brightness.light),
      darkTheme: lafzTheme(Brightness.dark),
      home: LafzShell(
        repository: widget.repository,
        initialHome: widget.initialHome,
        themeMode: _themeMode,
        onThemeModeChanged: (mode) => setState(() => _themeMode = mode),
      ),
    );
  }
}

/// The four main tabs and the bottom navigation bar.
class LafzShell extends StatefulWidget {
  const LafzShell({
    super.key,
    required this.repository,
    this.initialHome,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final DictionaryDataSource repository;
  final HomeSnapshot? initialHome;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<LafzShell> createState() => _LafzShellState();
}

class _LafzShellState extends State<LafzShell> {
  final _homeKey = GlobalKey<HomeTabState>();
  int _tab = 0;
  Timer? _exitTimer;
  bool _exitArmed = false;

  ExploreDataSource? get _explore {
    final repository = widget.repository;
    return repository is ExploreDataSource
        ? repository as ExploreDataSource
        : null;
  }

  @override
  void dispose() {
    _exitTimer?.cancel();
    super.dispose();
  }

  void _recordVisit(EntrySummary result) {
    final explore = _explore;
    if (explore == null) return;
    unawaited(explore.recordRecent(result.word).catchError((Object _) {}));
  }

  /// Opens a word from any tab and adds it to the recent words.
  Future<void> _openEntry(EntrySummary result) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _recordVisit(result);
    await Navigator.of(context).push(
      LafzRoute<void>(
        builder: (_) => WordDetailPage(
          repository: widget.repository,
          summary: result,
          onVisit: _recordVisit,
        ),
      ),
    );
  }

  void _selectTab(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = index);
    if (index == 0) _homeKey.currentState?.refresh();
  }

  /// Back: other tabs return to Words, Words clears its search, then a second
  /// press is needed to leave the app.
  void _onBackPressed() {
    if (_tab != 0) {
      _selectTab(0);
      return;
    }
    if (_homeKey.currentState?.consumeBack() ?? false) return;

    setState(() => _exitArmed = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
        ),
      );
    _exitTimer?.cancel();
    _exitTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _exitArmed = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: _exitArmed && _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBackPressed();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            HomeTab(
              key: _homeKey,
              repository: widget.repository,
              initialHome: widget.initialHome,
              onOpenEntry: _openEntry,
            ),
            BrowseTab(
              repository: widget.repository,
              onOpenEntry: _openEntry,
            ),
            PracticeTab(repository: widget.repository),
            ProfileTab(
              repository: widget.repository,
              onOpenEntry: _openEntry,
              themeMode: widget.themeMode,
              onThemeModeChanged: widget.onThemeModeChanged,
            ),
          ],
        ),
        bottomNavigationBar: keyboardOpen
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: scheme.outlineVariant)),
                ),
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _selectTab,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home_rounded),
                      label: 'Words',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.grid_view_outlined),
                      selectedIcon: Icon(Icons.grid_view_rounded),
                      label: 'Browse',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.school_outlined),
                      selectedIcon: Icon(Icons.school_rounded),
                      label: 'Practice',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: 'Profile',
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
