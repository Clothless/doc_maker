import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../../../app/theme.dart';
import '../../data/pdf_generator_service.dart';
import '../../data/pdf_share_service.dart';
import '../../data/pdf_storage_repository.dart';
import '../../domain/pdf_page_layout.dart';
import '../../domain/saved_pdf_document.dart';
import '../../domain/scanned_page.dart';

/// Fixed auto-detect + auto-crop scanner configuration used across the app.
ScannerConfig buildAutoScannerConfig() {
  return const ScannerConfig.directDocument(
    documentType: DocumentType.auto,
    autoCrop: true,
    enableAutoCapture: true,
    defaultFilter: ScanFilterType.enhanced,
    accentColor: DocMakerColors.laserMint,
    frameColor: DocMakerColors.laserMint,
    showFrameCornerDots: true,
    labels: ScannerLabels(
      searching: 'Point camera at a page',
      moveCloser: 'Move closer to the page',
      tooDark: 'Low light — tap flash if needed',
      holdStillBlur: 'Hold steady to focus',
      holdSteady: 'Scanning automatically...',
      capturing: 'Page captured!',
    ),
  );
}

/// Provides the [PdfGeneratorService] singleton.
final pdfGeneratorServiceProvider = Provider<PdfGeneratorService>((ref) {
  return const PdfGeneratorService();
});

/// Provides the [PdfStorageRepository] implementation.
final pdfStorageRepositoryProvider = Provider<PdfStorageRepository>((ref) {
  return LocalPdfStorageRepository();
});

/// Provides the [PdfShareService] implementation.
final pdfShareServiceProvider = Provider<PdfShareService>((ref) {
  return const PlatformPdfShareService();
});

/// Holds the ordered list of scanned pages in the current draft document.
final draftPagesProvider =
    NotifierProvider<DraftPagesNotifier, List<ScannedPage>>(
  DraftPagesNotifier.new,
);

/// State notifier for managing draft scanned pages before PDF generation.
class DraftPagesNotifier extends Notifier<List<ScannedPage>> {
  int _nextId = 1;

  @override
  List<ScannedPage> build() => const <ScannedPage>[];

  /// Appends a newly captured [ScannedDocument] as the next page.
  void addDocument(ScannedDocument document) {
    final id = 'page_${_nextId++}_${DateTime.now().microsecondsSinceEpoch}';
    final page = ScannedPage.fromScannedDocument(id: id, document: document);
    state = <ScannedPage>[...state, page];
  }

  /// Replaces an existing page after retaking it with the camera.
  void updatePage(String id, ScannedDocument updatedDocument) {
    state = <ScannedPage>[
      for (final page in state)
        if (page.id == id) page.copyWithDocument(updatedDocument) else page,
    ];
  }

  /// Removes the page with [id] from the draft.
  void removePage(String id) {
    state = state.where((page) => page.id != id).toList(growable: false);
  }

  /// Reorders a page from [oldIndex] to [newIndex] (matching `ReorderableListView`).
  void reorderPages(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    var targetIndex = newIndex;
    if (oldIndex < targetIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0 ||
        targetIndex >= state.length ||
        oldIndex == targetIndex) {
      return;
    }

    final updated = List<ScannedPage>.of(state);
    final moved = updated.removeAt(oldIndex);
    updated.insert(targetIndex, moved);
    state = List<ScannedPage>.unmodifiable(updated);
  }

  /// Clears all pages from the current draft.
  void clear() {
    state = const <ScannedPage>[];
  }
}

/// Manages the persisted list of saved PDF documents.
final savedPdfsProvider =
    AsyncNotifierProvider<SavedPdfsNotifier, List<SavedPdfDocument>>(
  SavedPdfsNotifier.new,
);

/// Async notifier coordinating PDF generation and filesystem persistence.
class SavedPdfsNotifier extends AsyncNotifier<List<SavedPdfDocument>> {
  @override
  FutureOr<List<SavedPdfDocument>> build() {
    return ref.watch(pdfStorageRepositoryProvider).listDocuments();
  }

  /// Reloads saved PDFs from disk.
  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(pdfStorageRepositoryProvider).listDocuments(),
    );
  }

  /// Builds a multi-page PDF from [pages] and saves it under [title].
  Future<SavedPdfDocument> createAndSavePdf({
    required List<ScannedPage> pages,
    required String title,
    required PdfPageLayout layout,
  }) async {
    final generator = ref.read(pdfGeneratorServiceProvider);
    final repository = ref.read(pdfStorageRepositoryProvider);

    final pdfBytes = await generator.buildPdf(
      pageImages: pages.map((p) => p.imageBytes).toList(growable: false),
      layout: layout,
      title: title,
    );

    final saved = await repository.savePdf(
      title: title,
      pdfBytes: pdfBytes,
      pageCount: pages.length,
    );

    final updatedList = await repository.listDocuments();
    state = AsyncValue.data(updatedList);
    return saved;
  }

  /// Deletes [document] from disk and updates state.
  Future<void> deleteDocument(SavedPdfDocument document) async {
    final repository = ref.read(pdfStorageRepositoryProvider);
    await repository.deleteDocument(document);
    final updatedList = await repository.listDocuments();
    state = AsyncValue.data(updatedList);
  }

  /// Renames [document] to [newTitle] and updates state.
  Future<SavedPdfDocument> renameDocument(
    SavedPdfDocument document,
    String newTitle,
  ) async {
    final repository = ref.read(pdfStorageRepositoryProvider);
    final updated = await repository.renameDocument(document, newTitle);
    final updatedList = await repository.listDocuments();
    state = AsyncValue.data(updatedList);
    return updated;
  }
}
