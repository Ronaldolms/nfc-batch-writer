import 'package:flutter/material.dart';

import 'screens/catalog_tab.dart';
import 'screens/poker_tab.dart';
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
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

  void _showQuickGuide(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.nfc_rounded),
            SizedBox(width: 8),
            Text('Guia Rápido — NFC Studio Pro'),
          ],
        ),
        content: const SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '1. Escolher Conteúdo (Aba Catálogo)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Toque em um Modelo Pronto (1 Clique) ou escolha qualquer um dos 32 tipos NFC. Use variáveis como {n:4}, {rand8}, {uuid} e {hex8} para gerar tags únicas.',
                ),
                SizedBox(height: 10),
                Text(
                  '2. Gravar 100% GRÁTIS no iPhone',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Instale o app gratuito "NFC TagWriter by NXP" na App Store. Na aba Fila ou Pro/1M, baixe o arquivo .csv no formato NXP TagWriter e abra em Write tags → Write from CSV.',
                ),
                SizedBox(height: 10),
                Text(
                  '3. Produção em Massa (1.000.000 de Tags)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Na aba Pro / 1M, gere blocos automáticos de 10.000 ou 50.000 tags por arquivo CSV com avanço automático de numeração e prévia instantânea de bytes/chip.',
                ),
                SizedBox(height: 10),
                Text(
                  '4. Analisar & Auditar Tags (Aba Analisar)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Inspecione fabricante, chip, memória livre, UID em 4 formatos, Hex Dump, Auditoria QA automática contra a Fila e exporte o inventário completo em CSV.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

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
          'Poker NFC Studio ♠♥♦♣',
          'Ferramentas Pro & 1M Tags',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text(titles[_tabIndex]),
            actions: [
              if (widget.controller.simulationMode)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Chip(
                    avatar: const Icon(Icons.science, size: 15),
                    label: const Text('Simulação'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              IconButton(
                tooltip: 'Alternar tema (Auto / Escuro / Claro)',
                onPressed: widget.controller.cycleThemeMode,
                icon: Icon(_themeIcon(widget.controller.themeMode)),
              ),
              IconButton(
                tooltip: 'Guia Rápido',
                onPressed: () => _showQuickGuide(context),
                icon: const Icon(Icons.help_outline_rounded),
              ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              CatalogTab(
                controller: widget.controller,
                onAddedToQueue: () => setState(() => _tabIndex = 1),
                onGoToTools: () => setState(() => _tabIndex = 5),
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
                onGoToPoker: () => setState(() => _tabIndex = 4),
              ),
              PokerTab(
                controller: widget.controller,
                onGoToQueue: () => setState(() => _tabIndex = 1),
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
                label: 'Ler',
              ),
              const NavigationDestination(
                icon: Icon(Icons.casino_outlined),
                selectedIcon: Icon(Icons.casino_rounded),
                label: 'Poker',
              ),
              const NavigationDestination(
                icon: Icon(Icons.build_circle_outlined),
                selectedIcon: Icon(Icons.build_circle_rounded),
                label: 'Pro/1M',
              ),
            ],
          ),
        );
      },
    );
  }
}
