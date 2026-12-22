import 'package:flutter/material.dart';

import 'screens/more_pro_tab.dart';
import 'screens/poker_tab.dart';
import 'screens/quick_write_home_tab.dart';
import 'screens/reader_tab.dart';
import 'state/batch_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NfcBatchWriterApp());
}

class NfcBatchWriterApp extends StatefulWidget {
  const NfcBatchWriterApp({super.key});

  @override
  State<NfcBatchWriterApp> createState() => _NfcBatchWriterAppState();
}

class _NfcBatchWriterAppState extends State<NfcBatchWriterApp> {
  final BatchController _controller = BatchController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'NFC Studio Pro',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF006D77),
              brightness: Brightness.light,
            ),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF00B4D8),
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          themeMode: _controller.themeMode,
          home: _HomeShell(controller: _controller),
        );
      },
    );
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.controller});

  final BatchController controller;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tabIndex = 0;

  IconData _themeIcon(ThemeMode mode) => switch (mode) {
        ThemeMode.dark => Icons.dark_mode_rounded,
        ThemeMode.light => Icons.light_mode_rounded,
        ThemeMode.system => Icons.brightness_auto_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final pending = widget.controller.pendingCount;
        const titles = [
          'Gravar Tag NFC',
          'Ler Tag NFC',
          'Poker NFC ♠♥♦♣',
          'Ferramentas Pro & Lotes',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text(titles[_tabIndex]),
            actions: [
              if (widget.controller.simulationMode)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Chip(
                    avatar: Icon(Icons.science, size: 14),
                    label: Text('Simulação', style: TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              IconButton(
                tooltip: 'Alternar tema',
                onPressed: widget.controller.cycleThemeMode,
                icon: Icon(_themeIcon(widget.controller.themeMode)),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              QuickWriteHomeTab(
                controller: widget.controller,
                onOpenQueueManager: () => setState(() => _tabIndex = 3),
              ),
              ReaderTab(
                controller: widget.controller,
                onClonedToQueue: () => setState(() => _tabIndex = 0),
                onGoToPoker: () => setState(() => _tabIndex = 2),
              ),
              PokerTab(
                controller: widget.controller,
                onGoToQueue: () => setState(() => _tabIndex = 3),
              ),
              MoreProTab(
                controller: widget.controller,
                onGoToWrite: () => setState(() => _tabIndex = 0),
                onGoToRead: () => setState(() => _tabIndex = 1),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
            destinations: [
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: widget.controller.isSessionActive,
                  child: const Icon(Icons.nfc_outlined),
                ),
                selectedIcon: const Icon(Icons.nfc),
                label: 'Gravar',
              ),
              const NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                selectedIcon: Icon(Icons.document_scanner),
                label: 'Ler',
              ),
              const NavigationDestination(
                icon: Icon(Icons.casino_outlined),
                selectedIcon: Icon(Icons.casino_rounded),
                label: 'Poker',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.grid_view_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.grid_view_rounded),
                ),
                label: 'Mais',
              ),
            ],
          ),
        );
      },
    );
  }
}
