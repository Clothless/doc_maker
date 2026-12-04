import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../domain/scanned_page.dart';
import '../providers/scanner_providers.dart';

/// Full-screen viewer for inspecting, re-editing, or deleting a scanned page.
class PagePreviewScreen extends ConsumerStatefulWidget {
  /// Creates a [PagePreviewScreen].
  const PagePreviewScreen({
    super.key,
    required this.pageId,
    required this.pageNumber,
  });

  /// Identifier of the page in [draftPagesProvider].
  final String pageId;

  /// 1-based page position shown in the app bar.
  final int pageNumber;

  @override
  ConsumerState<PagePreviewScreen> createState() => _PagePreviewScreenState();
}

class _PagePreviewScreenState extends ConsumerState<PagePreviewScreen> {
  bool _isOpeningEditor = false;

  Future<void> _editPage(ScannedPage page) async {
    setState(() => _isOpeningEditor = true);
    try {
      Uint8List bytesToEdit = page.imageBytes;
      final rawPath = page.sourceFilePath;
      if (rawPath != null && rawPath.isNotEmpty) {
        final rawFile = File(rawPath);
        if (await rawFile.exists()) {
          bytesToEdit = await rawFile.readAsBytes();
        }
      }

      if (!mounted) return;
      final edited = await SmartDocScanner.editImageBytes(
        context,
        imageBytes: bytesToEdit,
        documentType: page.documentType,
        sourceFilePath: page.sourceFilePath,
        config: ScannerConfig.interactive(
          documentType: page.documentType,
          defaultFilter: page.appliedFilter,
          accentColor: Theme.of(context).colorScheme.primary,
        ),
      );

      if (!mounted || edited == null) return;
      ref.read(draftPagesProvider.notifier).updatePage(page.id, edited);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open editor: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningEditor = false);
      }
    }
  }

  void _deletePage(ScannedPage page) {
    ref.read(draftPagesProvider.notifier).removePage(page.id);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pages = ref.watch(draftPagesProvider);
    final matchIndex = pages.indexWhere((p) => p.id == widget.pageId);

    if (matchIndex == -1) {
      return Scaffold(
        appBar: AppBar(title: Text('Page ${widget.pageNumber}')),
        body: const Center(child: Text('This page is no longer in the draft.')),
      );
    }

    final page = pages[matchIndex];
    final currentNumber = matchIndex + 1;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Page $currentNumber of ${pages.length}'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Delete page',
            onPressed: () => _deletePage(page),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Container(
              width: double.infinity,
              color: theme.colorScheme.surfaceContainerLowest,
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Image.memory(
                      page.imageBytes,
                      fit: BoxFit.contain,
                      semanticLabel: 'Scanned page $currentNumber preview',
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      Chip(
                        avatar: const Icon(Icons.aspect_ratio_rounded, size: 16),
                        label: Text('${page.width} × ${page.height}'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
                        label: Text(page.appliedFilter.label),
                      ),
                      Chip(
                        avatar: const Icon(Icons.storage_rounded, size: 16),
                        label: Text(page.formattedSize),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _isOpeningEditor ? null : () => _editPage(page),
                    icon: _isOpeningEditor
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.crop_rotate_rounded),
                    label: Text(
                      _isOpeningEditor
                          ? 'Opening editor...'
                          : 'Adjust Crop & Filter',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
