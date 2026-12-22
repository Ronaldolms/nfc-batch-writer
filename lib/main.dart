import 'package:flutter/material.dart';

import 'screens/catalog_tab.dart';
import 'screens/queue_tab.dart';
import 'screens/reader_tab.dart';
import 'screens/tools_tab.dart';
import 'screens/writer_tab.dart';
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
    return MaterialApp(
      title: 'NFC Studio Pro — Batch Writer',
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
      themeMode: ThemeMode.system,
      home: _HomeShell(controller: _controller),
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final pending = widget.controller.pendingCount;
        const titles = [
          'NFC Studio Pro — Catálogo',
          'Fila Sequencial (Lote)',
          'Gravar Lote NFC',
          'Analisar & Auditar Tag',
          'Ferramentas Pro & 1M Tags',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text(titles[_tabIndex]),
            actions: [
              if (widget.controller.simulationMode)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Chip(
                    avatar: const Icon(Icons.science, size: 16),
                    label: const Text('Simulação'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              CatalogTab(
                controller: widget.controller,
                onAddedToQueue: () => setState(() => _tabIndex = 1),
                onGoToTools: () => setState(() => _tabIndex = 4),
              ),
              QueueTab(
                controller: widget.controller,
                onGoToCatalog: () => setState(() => _tabIndex = 0),
                onGoToWriter: () => setState(() => _tabIndex = 2),
              ),
              WriterTab(
                controller: widget.controller,
                onGoToQueue: () => setState(() => _tabIndex = 1),
              ),
              ReaderTab(
                controller: widget.controller,
                onClonedToQueue: () => setState(() => _tabIndex = 1),
              ),
              ToolsTab(
                controller: widget.controller,
                onGoToReader: () => setState(() => _tabIndex = 3),
                onGoToQueue: () => setState(() => _tabIndex = 1),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.apps_outlined),
                selectedIcon: Icon(Icons.apps_rounded),
                label: 'Catálogo',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.queue_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  child: const Icon(Icons.queue),
                ),
                label: 'Fila',
              ),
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
                label: 'Analisar',
              ),
              const NavigationDestination(
                icon: Icon(Icons.build_circle_outlined),
                selectedIcon: Icon(Icons.build_circle_rounded),
                label: 'Pro / 1M',
              ),
            ],
          ),
        );
      },
    );
  }
}
