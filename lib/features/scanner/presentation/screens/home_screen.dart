import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../../../app/theme.dart';
import '../../../../app/widgets/doc_maker_logo.dart';
import '../../data/pdf_share_service.dart';
import '../../domain/saved_pdf_document.dart';
import '../../domain/scanned_page.dart';
import '../providers/scanner_providers.dart';
import '../widgets/create_pdf_sheet.dart';
import 'page_preview_screen.dart';

/// Function signature for launching the document scanner UI.
typedef ScanDocumentCallback = Future<ScannedDocument?> Function(
  BuildContext context,
  ScannerConfig config,
);

/// Primary home screen with a simplified auto-scan PDF builder and PDF library.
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
      final config = buildAutoScannerConfig();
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
        scrollable: true,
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
    await _showPdfCreatedSheet(saved);
  }

  Rect? _shareOriginFromContext(BuildContext? originContext) {
    final renderObject = originContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      final origin = renderObject.localToGlobal(Offset.zero);
      if (renderObject.size.width > 0 && renderObject.size.height > 0) {
        return origin & renderObject.size;
      }
    }
    return null;
  }

  Future<void> _showPdfCreatedSheet(SavedPdfDocument saved) async {
    final pageCount = saved.pageCount ?? 1;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 32,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'PDF Created',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${saved.title}.pdf • $pageCount '
                  '${pageCount == 1 ? 'page' : 'pages'} • ${saved.formattedSize}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final origin = _shareOriginFromContext(sheetContext);
                          Navigator.of(sheetContext).pop();
                          _sharePdf(saved, origin: origin);
                        },
                        icon: const Icon(Icons.share_outlined),
                        label: const Text(
                          'Share PDF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _openPdf(saved);
                        },
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text(
                          'Open PDF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    ref.read(draftPagesProvider.notifier).clear();
                    Navigator.of(sheetContext).pop();
                    setState(() => _selectedTab = 1);
                  },
                  child: const Text(
                    'View in My PDFs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openPdf(SavedPdfDocument doc) async {
    try {
      final outcome = await ref.read(pdfShareServiceProvider).openPdf(doc);
      if (!mounted) return;
      switch (outcome.status) {
        case PdfOpenStatus.opened:
          return;
        case PdfOpenStatus.noViewerInstalled:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('No PDF viewer app found on this device.'),
              action: SnackBarAction(
                label: 'Share',
                onPressed: () => _sharePdf(doc),
              ),
            ),
          );
        case PdfOpenStatus.fileMissing:
        case PdfOpenStatus.failed:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Could not open PDF: ${outcome.message ?? 'Unknown error'}',
              ),
            ),
          );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open PDF: $e')),
      );
    }
  }

  Future<void> _sharePdf(SavedPdfDocument doc, {Rect? origin}) async {
    try {
      await ref.read(pdfShareServiceProvider).sharePdf(
            doc,
            sharePositionOrigin: origin ?? _shareOriginFromContext(context),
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
        scrollable: true,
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
        scrollable: true,
        title: const Text('Delete PDF?'),
        content: Text('Delete "${doc.title}.pdf" permanently?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DocMakerColors.pdfCoral,
            ),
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
    final savedPdfs = ref.watch(savedPdfsProvider);
    final pdfCount = savedPdfs.valueOrNull?.length ?? 0;

    return Scaffold(
      appBar: _selectedTab == 0
          ? AppBar(
              title: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DocMakerLogo(size: 30, borderRadius: 8),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'DocMaker',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                if (pages.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear draft',
                    onPressed: _confirmClearDraft,
                    icon: const Icon(Icons.delete_sweep_outlined),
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
      body: SafeArea(
        top: false,
        bottom: false,
        child: IndexedStack(
          index: _selectedTab,
          children: <Widget>[
            _ScanBuilderTab(
              pages: pages,
              isScanning: _isScanning,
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
                      scanDocument: widget.scanDocument,
                    ),
                  ),
                );
              },
            ),
            _SavedPdfsTab(
              savedPdfs: savedPdfs,
              onRefresh: () => ref.read(savedPdfsProvider.notifier).refresh(),
              onOpenPdf: _openPdf,
              onSharePdf: (doc, origin) => _sharePdf(doc, origin: origin),
              onRenamePdf: _renamePdf,
              onDeletePdf: _deletePdf,
            ),
          ],
        ),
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

class _ScanBuilderTab extends StatefulWidget {
  const _ScanBuilderTab({
    required this.pages,
    required this.isScanning,
    required this.onScanPage,
    required this.onCreatePdf,
    required this.onReorder,
    required this.onDeletePage,
    required this.onOpenPage,
  });

  final List<ScannedPage> pages;
  final bool isScanning;
  final VoidCallback onScanPage;
  final VoidCallback onCreatePdf;
  final void Function(int oldIndex, int newIndex) onReorder;
  final void Function(String id) onDeletePage;
  final void Function(ScannedPage page, int pageNumber) onOpenPage;

  @override
  State<_ScanBuilderTab> createState() => _ScanBuilderTabState();
}

class _ScanBuilderTabState extends State<_ScanBuilderTab> {
  int? _draggingIndex;

  @override
  void didUpdateWidget(covariant _ScanBuilderTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_draggingIndex != null && _draggingIndex! >= widget.pages.length) {
      _draggingIndex = null;
    }
  }

  Widget _buildProxyDecorator(
    Widget child,
    int index,
    Animation<double> animation,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, proxyChild) {
        final t = Curves.easeOutCubic.transform(animation.value);
        final scale = lerpDouble(1.0, 1.03, t) ?? 1.0;
        final elevation = lerpDouble(0.0, 10.0, t) ?? 0.0;
        return Transform.scale(
          scale: scale,
          child: Material(
            color: Colors.transparent,
            elevation: elevation,
            shadowColor: Colors.black38,
            borderRadius: BorderRadius.circular(16),
            child: proxyChild,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pages = widget.pages;
    final canReorder = pages.length > 1;
    final draggingIndex = _draggingIndex;

    final String headerText;
    if (draggingIndex != null) {
      headerText = 'Moving Page ${draggingIndex + 1} — drop to place';
    } else if (pages.length == 1) {
      headerText = '1 page • Add another page to reorder';
    } else {
      headerText = '${pages.length} pages • Drag handle or hold to reorder';
    }

    return Column(
      children: <Widget>[
        if (pages.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: <Widget>[
                if (draggingIndex != null) ...<Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    headerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: draggingIndex != null
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: draggingIndex != null
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: pages.isEmpty
              ? _EmptyDraftView(
                  isScanning: widget.isScanning,
                  onScanPage: widget.onScanPage,
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  buildDefaultDragHandles: false,
                  itemCount: pages.length,
                  proxyDecorator: _buildProxyDecorator,
                  onReorderStart: (index) {
                    HapticFeedback.mediumImpact();
                    setState(() => _draggingIndex = index);
                  },
                  onReorderEnd: (_) {
                    if (_draggingIndex != null) {
                      setState(() => _draggingIndex = null);
                    }
                  },
                  onReorder: (oldIndex, newIndex) {
                    HapticFeedback.selectionClick();
                    setState(() => _draggingIndex = null);
                    widget.onReorder(oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    final pageNumber = index + 1;
                    return _DraftPageTile(
                      key: ValueKey<String>(page.id),
                      index: index,
                      pageNumber: pageNumber,
                      page: page,
                      canReorder: canReorder,
                      isDragging: draggingIndex == index,
                      onTap: () => widget.onOpenPage(page, pageNumber),
                      onDelete: () => widget.onDeletePage(page.id),
                      onMoveUp: canReorder && index > 0
                          ? () => widget.onReorder(index, index - 1)
                          : null,
                      onMoveDown: canReorder && index < pages.length - 1
                          ? () => widget.onReorder(index, index + 2)
                          : null,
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
                    onPressed: widget.isScanning ? null : widget.onScanPage,
                    icon: const Icon(Icons.add_a_photo_rounded),
                    label: const Text(
                      'Add Page',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: widget.isScanning ? null : widget.onCreatePdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(
                      'Create PDF (${pages.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 420;
        final logoSize = isCompact ? 60.0 : 80.0;
        final verticalGap = isCompact ? 12.0 : 20.0;

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: 24,
            vertical: isCompact ? 14 : 20,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - (isCompact ? 28 : 40))
                  .clamp(0.0, double.infinity),
              minWidth: double.infinity,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                DocMakerLogo(size: logoSize, borderRadius: isCompact ? 16 : 22),
                SizedBox(height: verticalGap),
                Text(
                  'Turn pages into a PDF',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Point your camera at any document — auto-detect and auto-crop capture each page cleanly.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: isCompact ? 12 : 18),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    _FeatureBadge(
                      icon: Icons.center_focus_strong_rounded,
                      label: 'Auto-Detect',
                    ),
                    _FeatureBadge(
                      icon: Icons.crop_free_rounded,
                      label: 'Auto-Crop',
                    ),
                    _FeatureBadge(
                      icon: Icons.picture_as_pdf_rounded,
                      label: 'Multi-Page PDF',
                    ),
                  ],
                ),
                SizedBox(height: isCompact ? 16 : 24),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isScanning ? null : onScanPage,
                      icon: isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.camera_alt_rounded),
                      label: Text(
                        isScanning ? 'Opening Camera...' : 'Scan First Page',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FeatureBadge extends StatelessWidget {
  const _FeatureBadge({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(120),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
    required this.canReorder,
    required this.isDragging,
    required this.onTap,
    required this.onDelete,
    this.onMoveUp,
    this.onMoveDown,
  });

  final int index;
  final int pageNumber;
  final ScannedPage page;
  final bool canReorder;
  final bool isDragging;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final customActions = <CustomSemanticsAction, VoidCallback>{
      if (onMoveUp != null)
        const CustomSemanticsAction(label: 'Move page up'): onMoveUp!,
      if (onMoveDown != null)
        const CustomSemanticsAction(label: 'Move page down'): onMoveDown!,
    };

    return Semantics(
      customSemanticsActions: customActions.isEmpty ? null : customActions,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDragging
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant.withAlpha(130),
            width: isDragging ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(canReorder ? 6 : 12, 10, 6, 10),
          child: Row(
            children: <Widget>[
              if (canReorder) ...<Widget>[
                Semantics(
                  label: 'Drag handle for page $pageNumber',
                  hint: 'Drag up or down to reorder',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: ReorderableDragStartListener(
                      index: index,
                      child: SizedBox(
                        width: 44,
                        height: 74,
                        child: Center(
                          child: Container(
                            width: 34,
                            height: 54,
                            decoration: BoxDecoration(
                              color: isDragging
                                  ? theme.colorScheme.primary.withAlpha(32)
                                  : theme.colorScheme.surfaceContainer
                                      .withAlpha(180),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              size: 22,
                              color: isDragging
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: ReorderableDelayedDragStartListener(
                  index: index,
                  enabled: canReorder,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 54,
                              height: 72,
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
                                    color: theme.colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Page $pageNumber',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color:
                                          theme.colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${page.width} × ${page.height} px • ${page.formattedSize}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
  final void Function(SavedPdfDocument doc, Rect? origin) onSharePdf;
  final void Function(SavedPdfDocument doc) onRenamePdf;
  final void Function(SavedPdfDocument doc) onDeletePdf;

  Rect? _buttonOrigin(BuildContext context) {
    final renderObj = context.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      return renderObj.localToGlobal(Offset.zero) & renderObj.size;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return savedPdfs.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
              minWidth: double.infinity,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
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
      ),
      data: (docs) {
        if (docs.isEmpty) {
          return RefreshIndicator(
            onRefresh: onRefresh,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 48)
                        .clamp(0.0, double.infinity),
                    minWidth: double.infinity,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.picture_as_pdf_outlined,
                        size: 56,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'No PDFs Yet',
                        textAlign: TextAlign.center,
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
                  contentPadding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: DocMakerColors.pdfCoral.withAlpha(24),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: DocMakerColors.pdfCoral,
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
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Builder(
                        builder: (buttonContext) => IconButton(
                          tooltip: 'Share ${doc.title}.pdf',
                          onPressed: () =>
                              onSharePdf(doc, _buttonOrigin(buttonContext)),
                          icon: const Icon(Icons.share_outlined),
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More options',
                        onSelected: (value) {
                          if (value == 'open') {
                            onOpenPdf(doc);
                          } else if (value == 'rename') {
                            onRenamePdf(doc);
                          } else if (value == 'delete') {
                            onDeletePdf(doc);
                          }
                        },
                        itemBuilder: (_) => const <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'open',
                            child: Text('Open'),
                          ),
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
