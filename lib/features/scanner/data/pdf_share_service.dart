import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/saved_pdf_document.dart';

/// Outcome returned when attempting to open a saved PDF in an external viewer.
enum PdfOpenStatus {
  /// PDF opened successfully in a native viewer.
  opened,

  /// No PDF viewer app is installed on the device.
  noViewerInstalled,

  /// The target PDF file could not be found on disk.
  fileMissing,

  /// Platform plugin reported an unexpected error.
  failed,
}

/// Result of calling [PdfShareService.openPdf].
class PdfOpenOutcome {
  /// Creates a [PdfOpenOutcome].
  const PdfOpenOutcome({
    required this.status,
    this.message,
  });

  /// High-level open result status.
  final PdfOpenStatus status;

  /// Optional diagnostic or user-facing message.
  final String? message;
}

/// Service contract for opening and sharing generated PDFs across platforms.
abstract class PdfShareService {
  /// Opens [document] with the device's default PDF viewer.
  Future<PdfOpenOutcome> openPdf(SavedPdfDocument document);

  /// Opens the native share sheet for [document].
  Future<void> sharePdf(
    SavedPdfDocument document, {
    Rect? sharePositionOrigin,
  });
}

/// Default platform implementation backed by `open_filex` and `share_plus`.
class PlatformPdfShareService implements PdfShareService {
  /// Creates a [PlatformPdfShareService].
  const PlatformPdfShareService();

  @override
  Future<PdfOpenOutcome> openPdf(SavedPdfDocument document) async {
    final file = File(document.filePath);
    if (!await file.exists()) {
      return const PdfOpenOutcome(
        status: PdfOpenStatus.fileMissing,
        message: 'PDF file could not be found on disk.',
      );
    }

    final result = await OpenFilex.open(
      document.filePath,
      type: 'application/pdf',
    );

    switch (result.type) {
      case ResultType.done:
        return const PdfOpenOutcome(status: PdfOpenStatus.opened);
      case ResultType.noAppToOpen:
        return PdfOpenOutcome(
          status: PdfOpenStatus.noViewerInstalled,
          message: result.message,
        );
      case ResultType.fileNotFound:
        return PdfOpenOutcome(
          status: PdfOpenStatus.fileMissing,
          message: result.message,
        );
      case ResultType.permissionDenied:
      case ResultType.error:
        return PdfOpenOutcome(
          status: PdfOpenStatus.failed,
          message: result.message,
        );
    }
  }

  @override
  Future<void> sharePdf(
    SavedPdfDocument document, {
    Rect? sharePositionOrigin,
  }) async {
    final file = File(document.filePath);
    if (!await file.exists()) {
      throw FileSystemException(
        'PDF file could not be found on disk.',
        document.filePath,
      );
    }

    await Share.shareXFiles(
      <XFile>[
        XFile(
          document.filePath,
          mimeType: 'application/pdf',
          name: document.fileName,
        ),
      ],
      subject: document.title,
      text: '${document.title}.pdf',
      sharePositionOrigin: sharePositionOrigin,
    );
  }
}
