import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/pdf_page_layout.dart';
import '../../domain/saved_pdf_document.dart';
import '../../domain/scanned_page.dart';
import '../providers/scanner_providers.dart';

/// Modal bottom sheet for naming and generating a multi-page PDF from [pages].
class CreatePdfSheet extends ConsumerStatefulWidget {
  /// Creates a [CreatePdfSheet].
  const CreatePdfSheet({
    super.key,
    required this.pages,
  });

  /// Ordered list of scanned pages to include in the PDF.
  final List<ScannedPage> pages;

  /// Presents the sheet and returns the created [SavedPdfDocument], or `null` if cancelled.
  static Future<SavedPdfDocument?> show(
    BuildContext context, {
    required List<ScannedPage> pages,
  }) {
    return showModalBottomSheet<SavedPdfDocument>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => CreatePdfSheet(pages: pages),
    );
  }

  @override
  ConsumerState<CreatePdfSheet> createState() => _CreatePdfSheetState();
}

class _CreatePdfSheetState extends ConsumerState<CreatePdfSheet> {
  late final TextEditingController _titleController;
  PdfPageLayout _layout = PdfPageLayout.fitImage;
  bool _isGenerating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: _defaultTitle());
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  String _defaultTitle() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Doc_${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}';
  }

  Future<void> _generatePdf() async {
    final rawTitle = _titleController.text.trim();
    if (rawTitle.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a file name for your PDF.';
      });
      return;
    }

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final saved = await ref.read(savedPdfsProvider.notifier).createAndSavePdf(
            pages: widget.pages,
            title: rawTitle,
            layout: _layout,
          );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isGenerating = false;
        _errorMessage = 'Failed to create PDF: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final pageCount = widget.pages.length;

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: viewInsetsBottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Create PDF',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$pageCount ${pageCount == 1 ? 'page' : 'pages'} ready — each photo becomes one page.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleController,
                enabled: !_isGenerating,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Document Name',
                  hintText: 'e.g. Receipt_2026',
                  suffixText: '.pdf',
                ),
                onSubmitted: (_) {
                  if (!_isGenerating) {
                    _generatePdf();
                  }
                },
              ),
              const SizedBox(height: 18),
              Text(
                'Page Sizing',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<PdfPageLayout>(
                segments: PdfPageLayout.values
                    .map(
                      (layout) => ButtonSegment<PdfPageLayout>(
                        value: layout,
                        label: Text(
                          layout.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                selected: <PdfPageLayout>{_layout},
                onSelectionChanged: _isGenerating
                    ? null
                    : (selection) {
                        setState(() => _layout = selection.first);
                      },
              ),
              const SizedBox(height: 8),
              Text(
                _layout.description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (_errorMessage != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _isGenerating ? null : _generatePdf,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded),
                label: Text(
                  _isGenerating
                      ? 'Generating PDF...'
                      : 'Save PDF ($pageCount ${pageCount == 1 ? 'page' : 'pages'})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
