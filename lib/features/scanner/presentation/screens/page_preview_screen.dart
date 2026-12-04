import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../../../app/theme.dart';
import '../../domain/scanned_page.dart';
import '../providers/scanner_providers.dart';

/// Full-screen viewer for inspecting, retaking, or deleting a scanned page.
class PagePreviewScreen extends ConsumerStatefulWidget {
  /// Creates a [PagePreviewScreen].
  const PagePreviewScreen({
    super.key,
    required this.pageId,
    required this.pageNumber,
    this.scanDocument,
  });

  /// Identifier of the page in [draftPagesProvider].
  final String pageId;

  /// 1-based page position shown in the app bar.
  final int pageNumber;

  /// Optional scanner launcher override for testing.
  final Future<ScannedDocument?> Function(
    BuildContext context,
    ScannerConfig config,
  )? scanDocument;

  @override
  ConsumerState<PagePreviewScreen> createState() => _PagePreviewScreenState();
}

class _PagePreviewScreenState extends ConsumerState<PagePreviewScreen> {
  bool _isRetaking = false;

  Future<void> _retakePage(ScannedPage page) async {
    if (_isRetaking) return;
    setState(() => _isRetaking = true);

    try {
      final config = buildAutoScannerConfig();
      final customScanner = widget.scanDocument;
      final scanFuture = customScanner != null
          ? customScanner(context, config)
          : SmartDocScanner.scan(context, config: config);
      final retaken = await scanFuture;

      if (!mounted || retaken == null) return;
      ref.read(draftPagesProvider.notifier).updatePage(page.id, retaken);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not retake page: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isRetaking = false);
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
        body: const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('This page is no longer in the draft.'),
            ),
          ),
        ),
      );
    }

    final page = pages[matchIndex];
    final currentNumber = matchIndex + 1;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Page $currentNumber of ${pages.length}'),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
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
          ),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '${page.width} × ${page.height} px • ${page.formattedSize}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _isRetaking ? null : () => _retakePage(page),
                            icon: _isRetaking
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.camera_alt_outlined),
                            label: Text(
                              _isRetaking ? 'Scanning...' : 'Retake',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => _deletePage(page),
                            style: FilledButton.styleFrom(
                              foregroundColor: DocMakerColors.pdfCoral,
                            ),
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text(
                              'Delete',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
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
}
