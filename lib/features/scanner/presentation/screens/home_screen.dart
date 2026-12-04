import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../domain/saved_pdf_document.dart';
import '../../domain/scanned_page.dart';
import '../../domain/scanner_preferences.dart';
import '../providers/scanner_providers.dart';
import '../widgets/create_pdf_sheet.dart';
import '../widgets/scanner_settings_sheet.dart';
import 'page_preview_screen.dart';

/// Function signature for launching the document scanner UI.
typedef ScanDocumentCallback = Future<ScannedDocument?> Function(
  BuildContext context,
  ScannerConfig config,
);

/// Primary home screen with a multi-page camera-to-PDF builder and PDF library.
class HomeScreen extends ConsumerStatefulWidget {
  /// Creates a [HomeScreen].
  const HomeScreen({
    super.key,
    this.scanDocument,
  });

  /// Optional scanner launcher override for testing.
  final ScanDocumentCallback? scanDocument;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _selectedTab = 0;
  bool _isScanning = false;

  Future<void> _scanNextPage() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);

    try {
      final prefs = ref.read(scannerPreferencesProvider);
      final config = prefs.toScannerConfig(
        accentColor: Theme.of(context).colorScheme.primary,
      );
      final customScanner = widget.scanDocument;
      final scanFuture = customScanner != null
          ? customScanner(context, config)
          : SmartDocScanner.scan(context, config: config);
      final scanned = await scanFuture;

      if (!mounted) return;
      if (scanned != null) {
        ref.read(draftPagesProvider.notifier).addDocument(scanned);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Scanner error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _confirmClearDraft() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear scanned pages?'),
        content: const Text(
          'This removes all pages from your current draft. Saved PDFs are not affected.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      ref.read(draftPagesProvider.notifier).clear();
    }
  }

  Future<void> _createPdf(List<ScannedPage> pages) async {
    final saved = await CreatePdfSheet.show(context, pages: pages);
    if (!mounted || saved == null) return;
    await _showPdfCreatedDialog(saved);
  }

  Future<void> _showPdfCreatedDialog(SavedPdfDocument saved) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.check_circle_rounded,
          size: 40,
          color: Theme.of(dialogContext).colorScheme.primary,
        ),
        title: const Text('PDF Created'),
        content: Text(
          '"${saved.title}.pdf" (${saved.pageCount ?? 1} '
          '${(saved.pageCount ?? 1) == 1 ? 'page' : 'pages'}, '
          '${saved.formattedSize}) is saved.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _openPdf(saved);
            },
            child: const Text('Open PDF'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _sharePdf(saved);
            },
            child: const Text('Share'),
          ),
          FilledButton(
            onPressed: () {
              ref.read(draftPagesProvider.notifier).clear();
              Navigator.of(dialogContext).pop();
              setState(() => _selectedTab = 1);
            },
            child: const Text('View in My PDFs'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPdf(SavedPdfDocument doc) async {
    try {
      final result = await OpenFilex.open(doc.filePath);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open PDF: ${result.message}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open PDF: $e')),
      );
    }
  }

  Future<void> _sharePdf(SavedPdfDocument doc) async {
    try {
      await Share.shareXFiles(
        <XFile>[XFile(doc.filePath, mimeType: 'application/pdf')],
        subject: doc.title,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not share PDF: $e')),
      );
    }
  }

  Future<void> _renamePdf(SavedPdfDocument doc) async {
    final controller = TextEditingController(text: doc.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename PDF'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Document Name',
            suffixText: '.pdf',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newTitle == null || newTitle.isEmpty || newTitle == doc.title) return;
    try {
      await ref.read(savedPdfsProvider.notifier).renameDocument(doc, newTitle);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rename failed: $e')),
      );
    }
  }

  Future<void> _deletePdf(SavedPdfDocument doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete PDF?'),
        content: Text('Delete "${doc.title}.pdf" permanently?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await ref.read(savedPdfsProvider.notifier).deleteDocument(doc);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(draftPagesProvider);
    final prefs = ref.watch(scannerPreferencesProvider);
    final savedPdfs = ref.watch(savedPdfsProvider);
    final pdfCount = savedPdfs.valueOrNull?.length ?? 0;

    return Scaffold(
      appBar: _selectedTab == 0
          ? AppBar(
              title: const Text('DocMaker'),
              actions: <Widget>[
                if (pages.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear draft',
                    onPressed: _confirmClearDraft,
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
                IconButton(
                  tooltip: 'Scanner settings',
                  onPressed: () => ScannerSettingsSheet.show(context),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            )
          : AppBar(
              title: const Text('My PDFs'),
              actions: <Widget>[
                IconButton(
                  tooltip: 'Refresh PDFs',
                  onPressed: () =>
                      ref.read(savedPdfsProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
      body: IndexedStack(
        index: _selectedTab,
        children: <Widget>[
          _ScanBuilderTab(
            pages: pages,
            prefs: prefs,
            isScanning: _isScanning,
            onOpenSettings: () => ScannerSettingsSheet.show(context),
            onScanPage: _scanNextPage,
            onCreatePdf: () => _createPdf(pages),
            onReorder: (oldIndex, newIndex) => ref
                .read(draftPagesProvider.notifier)
                .reorderPages(oldIndex, newIndex),
            onDeletePage: (id) =>
                ref.read(draftPagesProvider.notifier).removePage(id),
            onOpenPage: (page, pageNumber) {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => PagePreviewScreen(
                    pageId: page.id,
                    pageNumber: pageNumber,
                  ),
                ),
              );
            },
          ),
          _SavedPdfsTab(
            savedPdfs: savedPdfs,
            onRefresh: () => ref.read(savedPdfsProvider.notifier).refresh(),
            onOpenPdf: _openPdf,
            onSharePdf: _sharePdf,
            onRenamePdf: _renamePdf,
            onDeletePdf: _deletePdf,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pages.isNotEmpty,
              label: Text('${pages.length}'),
              child: const Icon(Icons.document_scanner_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pages.isNotEmpty,
              label: Text('${pages.length}'),
              child: const Icon(Icons.document_scanner_rounded),
            ),
            label: 'Scan & Build',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pdfCount > 0,
              label: Text('$pdfCount'),
              child: const Icon(Icons.folder_copy_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pdfCount > 0,
              label: Text('$pdfCount'),
              child: const Icon(Icons.folder_copy_rounded),
            ),
            label: 'My PDFs',
          ),
        ],
      ),
    );
  }
}

class _ScanBuilderTab extends StatelessWidget {
  const _ScanBuilderTab({
    required this.pages,
    required this.prefs,
    required this.isScanning,
    required this.onOpenSettings,
    required this.onScanPage,
    required this.onCreatePdf,
    required this.onReorder,
    required this.onDeletePage,
    required this.onOpenPage,
  });

  final List<ScannedPage> pages;
  final ScannerPreferences prefs;
  final bool isScanning;
  final VoidCallback onOpenSettings;
  final VoidCallback onScanPage;
  final VoidCallback onCreatePdf;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(String id) onDeletePage;
  final void Function(ScannedPage page, int pageNumber) onOpenPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: <Widget>[
        _ScannerStatusBar(
          prefs: prefs,
          onTap: onOpenSettings,
        ),
        Expanded(
          child: pages.isEmpty
              ? _EmptyDraftView(
                  isScanning: isScanning,
                  onScanPage: onScanPage,
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  buildDefaultDragHandles: false,
                  itemCount: pages.length,
                  onReorder: onReorder,
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    final pageNumber = index + 1;
                    return _DraftPageTile(
                      key: ValueKey<String>(page.id),
                      index: index,
                      pageNumber: pageNumber,
                      page: page,
                      onTap: () => onOpenPage(page, pageNumber),
                      onDelete: () => onDeletePage(page.id),
                    );
                  },
                ),
        ),
        if (pages.isNotEmpty)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: isScanning ? null : onScanPage,
                    icon: const Icon(Icons.add_a_photo_rounded),
                    label: const Text('Add Page'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: isScanning ? null : onCreatePdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: Text('Create PDF (${pages.length})'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ScannerStatusBar extends StatelessWidget {
  const _ScannerStatusBar({
    required this.prefs,
    required this.onTap,
  });

  final ScannerPreferences prefs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modeLabel = prefs.interactiveMode ? 'Studio' : 'Fast Capture';
    final cropLabel = prefs.autoCrop ? 'Auto-Crop' : 'Full Frame';

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.camera_alt_outlined,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${prefs.documentType.label} • ${prefs.defaultFilter.label} • $cropLabel • $modeLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Change',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyDraftView extends StatelessWidget {
  const _EmptyDraftView({
    required this.isScanning,
    required this.onScanPage,
  });

  final bool isScanning;
  final VoidCallback onScanPage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.document_scanner_rounded,
                size: 46,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Scan Pages into a PDF',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Capture pages with your camera — each photo becomes a page in your PDF. Reorder, crop, or enhance anytime before saving.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: isScanning ? null : onScanPage,
              icon: isScanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_rounded),
              label: Text(isScanning ? 'Opening Camera...' : 'Scan First Page'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftPageTile extends StatelessWidget {
  const _DraftPageTile({
    super.key,
    required this.index,
    required this.pageNumber,
    required this.page,
    required this.onTap,
    required this.onDelete,
  });

  final int index;
  final int pageNumber;
  final ScannedPage page;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: <Widget>[
              Semantics(
                label: 'Reorder page $pageNumber',
                child: ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 56,
                  height: 74,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Image.memory(
                    page.imageBytes,
                    fit: BoxFit.cover,
                    semanticLabel: 'Page $pageNumber thumbnail',
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Page $pageNumber',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${page.appliedFilter.label} • ${page.documentType.label}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${page.width} × ${page.height} • ${page.formattedSize}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove page $pageNumber',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedPdfsTab extends StatelessWidget {
  const _SavedPdfsTab({
    required this.savedPdfs,
    required this.onRefresh,
    required this.onOpenPdf,
    required this.onSharePdf,
    required this.onRenamePdf,
    required this.onDeletePdf,
  });

  final AsyncValue<List<SavedPdfDocument>> savedPdfs;
  final Future<void> Function() onRefresh;
  final void Function(SavedPdfDocument doc) onOpenPdf;
  final void Function(SavedPdfDocument doc) onSharePdf;
  final void Function(SavedPdfDocument doc) onRenamePdf;
  final void Function(SavedPdfDocument doc) onDeletePdf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return savedPdfs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                'Unable to load saved PDFs: $error',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: onRefresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (docs) {
        if (docs.isEmpty) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              children: <Widget>[
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.55,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 56,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No PDFs Yet',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Scan one or more pages in Scan & Build and tap Create PDF to save your first document.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final pageLabel = doc.pageCount == null
                  ? ''
                  : '${doc.pageCount} ${doc.pageCount == 1 ? 'page' : 'pages'} • ';

              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: () => onOpenPdf(doc),
                  contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.picture_as_pdf_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(
                    '${doc.title}.pdf',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '$pageLabel${doc.formattedSize} • ${_formatDate(doc.createdAt)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Share ${doc.title}.pdf',
                        onPressed: () => onSharePdf(doc),
                        icon: const Icon(Icons.share_outlined),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More options',
                        onSelected: (value) {
                          if (value == 'rename') {
                            onRenamePdf(doc);
                          } else if (value == 'delete') {
                            onDeletePdf(doc);
                          }
                        },
                        itemBuilder: (_) => const <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'rename',
                            child: Text('Rename'),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
