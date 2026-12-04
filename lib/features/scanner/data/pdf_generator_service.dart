import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/pdf_page_layout.dart';

/// Builds multi-page PDF documents from scanned page image bytes.
class PdfGeneratorService {
  /// Creates a [PdfGeneratorService].
  const PdfGeneratorService();

  /// Encodes [pageImages] into a multi-page PDF where each image becomes one page.
  ///
  /// Throws an [ArgumentError] if [pageImages] is empty or a [FormatException]
  /// if any page image has empty bytes.
  Future<Uint8List> buildPdf({
    required List<Uint8List> pageImages,
    PdfPageLayout layout = PdfPageLayout.fitImage,
    String? title,
  }) async {
    if (pageImages.isEmpty) {
      throw ArgumentError.value(
        pageImages,
        'pageImages',
        'At least one page image is required to build a PDF.',
      );
    }

    for (var i = 0; i < pageImages.length; i++) {
      if (pageImages[i].isEmpty) {
        throw FormatException('Page ${i + 1} has empty image bytes.');
      }
    }

    // Copy list so the background isolate operates on an immutable snapshot.
    final imagesCopy = List<Uint8List>.unmodifiable(pageImages);
    final sanitizedTitle = title?.trim();

    return Isolate.run(
      () => _buildPdfInIsolate(
        pageImages: imagesCopy,
        layout: layout,
        title: (sanitizedTitle == null || sanitizedTitle.isEmpty)
            ? null
            : sanitizedTitle,
      ),
    );
  }
}

Future<Uint8List> _buildPdfInIsolate({
  required List<Uint8List> pageImages,
  required PdfPageLayout layout,
  required String? title,
}) async {
  final document = pw.Document(
    title: title,
    author: 'DocMaker',
    creator: 'DocMaker',
  );

  for (final bytes in pageImages) {
    final memoryImage = pw.MemoryImage(bytes);
    final int rawWidth = memoryImage.width ?? 0;
    final int rawHeight = memoryImage.height ?? 0;
    final bool isLandscape = rawWidth > rawHeight && rawWidth > 0 && rawHeight > 0;

    switch (layout) {
      case PdfPageLayout.fitImage:
        const double referenceWidth = 595.28; // A4 width in PDF points
        final double pageHeight = (rawWidth > 0 && rawHeight > 0)
            ? referenceWidth * (rawHeight / rawWidth)
            : PdfPageFormat.a4.height;
        final pageFormat = PdfPageFormat(
          referenceWidth,
          pageHeight,
          marginAll: 0,
        );
        document.addPage(
          pw.Page(
            pageFormat: pageFormat,
            build: (_) => pw.FullPage(
              ignoreMargins: true,
              child: pw.Image(memoryImage, fit: pw.BoxFit.contain),
            ),
          ),
        );

      case PdfPageLayout.a4:
        final base = isLandscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
        document.addPage(
          pw.Page(
            pageFormat: base.copyWith(
              marginLeft: 16,
              marginTop: 16,
              marginRight: 16,
              marginBottom: 16,
            ),
            build: (_) => pw.Center(
              child: pw.Image(memoryImage, fit: pw.BoxFit.contain),
            ),
          ),
        );

      case PdfPageLayout.letter:
        final base =
            isLandscape ? PdfPageFormat.letter.landscape : PdfPageFormat.letter;
        document.addPage(
          pw.Page(
            pageFormat: base.copyWith(
              marginLeft: 16,
              marginTop: 16,
              marginRight: 16,
              marginBottom: 16,
            ),
            build: (_) => pw.Center(
              child: pw.Image(memoryImage, fit: pw.BoxFit.contain),
            ),
          ),
        );
    }
  }

  return document.save();
}
