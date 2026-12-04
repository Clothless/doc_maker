import 'dart:typed_data';

import 'package:smart_doc_scanner/smart_doc_scanner.dart';

/// Represents a single scanned camera page waiting to be assembled into a PDF.
class ScannedPage {
  /// Creates an immutable [ScannedPage].
  const ScannedPage({
    required this.id,
    required this.imageBytes,
    required this.width,
    required this.height,
    required this.appliedFilter,
    required this.documentType,
    required this.capturedAt,
    this.sourceFilePath,
  });

  /// Creates a [ScannedPage] from a completed [ScannedDocument].
  factory ScannedPage.fromScannedDocument({
    required String id,
    required ScannedDocument document,
    DateTime? capturedAt,
  }) {
    return ScannedPage(
      id: id,
      imageBytes: document.bytes,
      width: document.width,
      height: document.height,
      appliedFilter: document.appliedFilter,
      documentType: document.documentType,
      capturedAt: capturedAt ?? DateTime.now(),
      sourceFilePath: document.sourceFilePath,
    );
  }

  /// Unique identifier within the current draft session.
  final String id;

  /// Processed JPEG image bytes for this page.
  final Uint8List imageBytes;

  /// Pixel width of [imageBytes].
  final int width;

  /// Pixel height of [imageBytes].
  final int height;

  /// Image enhancement filter applied to this page.
  final ScanFilterType appliedFilter;

  /// Document preset active when this page was scanned.
  final DocumentType documentType;

  /// Timestamp when the page was captured.
  final DateTime capturedAt;

  /// Optional path to the raw camera image for non-destructive re-editing.
  final String? sourceFilePath;

  /// Aspect ratio (`width / height`) of this page.
  double get aspectRatio => height == 0 ? 1.0 : width / height;

  /// Human-readable file size of [imageBytes] in KB or MB.
  String get formattedSize {
    final bytes = imageBytes.lengthInBytes;
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  /// Returns a copy updated with the newly edited [ScannedDocument].
  ScannedPage copyWithDocument(ScannedDocument document) {
    return ScannedPage(
      id: id,
      imageBytes: document.bytes,
      width: document.width,
      height: document.height,
      appliedFilter: document.appliedFilter,
      documentType: document.documentType,
      capturedAt: capturedAt,
      sourceFilePath: document.sourceFilePath ?? sourceFilePath,
    );
  }
}
