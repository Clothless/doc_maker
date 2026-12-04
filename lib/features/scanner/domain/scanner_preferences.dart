import 'package:flutter/material.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

/// User preferences controlling how `SmartDocScanner` captures each page.
class ScannerPreferences {
  /// Creates [ScannerPreferences] with defaults suited for multi-page PDF scanning.
  const ScannerPreferences({
    this.documentType = DocumentType.document,
    this.defaultFilter = ScanFilterType.enhanced,
    this.autoCrop = true,
    this.enableAutoCapture = true,
    this.interactiveMode = false,
  });

  /// Active document geometry preset.
  final DocumentType documentType;

  /// Default enhancement filter applied to captured pages.
  final ScanFilterType defaultFilter;

  /// Whether detected documents are automatically perspective-cropped.
  final bool autoCrop;

  /// Whether shutter triggers automatically once the document is steady.
  final bool enableAutoCapture;

  /// When `true`, opens 4-point crop + filter studio after each shot.
  /// When `false`, returns each auto-cropped page directly for fast multi-page capture.
  final bool interactiveMode;

  /// Returns a copy with specified fields replaced.
  ScannerPreferences copyWith({
    DocumentType? documentType,
    ScanFilterType? defaultFilter,
    bool? autoCrop,
    bool? enableAutoCapture,
    bool? interactiveMode,
  }) {
    return ScannerPreferences(
      documentType: documentType ?? this.documentType,
      defaultFilter: defaultFilter ?? this.defaultFilter,
      autoCrop: autoCrop ?? this.autoCrop,
      enableAutoCapture: enableAutoCapture ?? this.enableAutoCapture,
      interactiveMode: interactiveMode ?? this.interactiveMode,
    );
  }

  /// Builds the corresponding [ScannerConfig] for `SmartDocScanner.scan`.
  ScannerConfig toScannerConfig({required Color accentColor}) {
    if (interactiveMode) {
      return ScannerConfig.interactive(
        documentType: documentType,
        enableAutoCapture: enableAutoCapture,
        autoCrop: autoCrop,
        defaultFilter: defaultFilter,
        accentColor: accentColor,
      );
    }

    return ScannerConfig.directDocument(
      documentType: documentType,
      enableAutoCapture: enableAutoCapture,
      autoCrop: autoCrop,
      defaultFilter: defaultFilter,
      accentColor: accentColor,
    );
  }
}
