import 'package:flutter/material.dart';

import '../state/batch_controller.dart';
import 'catalog_tab.dart';
import 'queue_tab.dart';
import 'tools_tab.dart';

/// Groups all advanced batch, 40-type catalog, and 1M-tag factory tools
/// cleanly under one "Mais" tab so the main Write/Read flow stays effortless.
class MoreProTab extends StatelessWidget {
  const MoreProTab({
    super.key,
    required this.controller,
    required this.onGoToWrite,
    required this.onGoToRead,
    this.initialSubTab = 0,
  });

  final BatchController controller;
  final VoidCallback onGoToWrite;
  final VoidCallback onGoToRead;
  final int initialSubTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialSubTab,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.queue_rounded, size: 18),
                text: 'Fila (${controller.totalCount})',
              ),
              const Tab(
                icon: Icon(Icons.apps_rounded, size: 18),
                text: '40 Tipos',
              ),
              const Tab(
                icon: Icon(Icons.factory_rounded, size: 18),
                text: 'Pro / 1M',
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                QueueTab(
                  controller: controller,
                  onGoToCatalog: () {},
                  onGoToWriter: onGoToWrite,
                ),
                CatalogTab(
                  controller: controller,
                  onAddedToQueue: onGoToWrite,
                  onGoToTools: () {},
                ),
                ToolsTab(
                  controller: controller,
                  onGoToReader: onGoToRead,
                  onGoToQueue: onGoToWrite,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
