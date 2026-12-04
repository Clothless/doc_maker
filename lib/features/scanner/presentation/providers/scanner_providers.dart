import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../../data/pdf_generator_service.dart';
import '../../data/pdf_storage_repository.dart';
import '../../domain/pdf_page_layout.dart';
import '../../domain/saved_pdf_document.dart';
import '../../domain/scanned_page.dart';
import '../../domain/scanner_preferences.dart';

/// Provides the [PdfGeneratorService] singleton.
final pdfGeneratorServiceProvider = Provider<PdfGeneratorService>((ref) {
  return const PdfGeneratorService();
});

/// Provides the [PdfStorageRepository] implementation.
final pdfStorageRepositoryProvider = Provider<PdfStorageRepository>((ref) {
  return LocalPdfStorageRepository();
});

/// Manages user-configurable scanner defaults (preset, filter, auto-crop, etc.).
final scannerPreferencesProvider =
    NotifierProvider<ScannerPreferencesNotifier, ScannerPreferences>(
  ScannerPreferencesNotifier.new,
);

/// State notifier for [ScannerPreferences].
class ScannerPreferencesNotifier extends Notifier<ScannerPreferences> {
  @override
  ScannerPreferences build() => const ScannerPreferences();

  /// Updates the active [DocumentType].
  void setDocumentType(DocumentType type) {
    state = state.copyWith(documentType: type);
  }

  /// Updates the default [ScanFilterType].
  void setDefaultFilter(ScanFilterType filter) {
    state = state.copyWith(defaultFilter: filter);
  }

  /// Toggles automatic perspective cropping.
  void setAutoCrop(bool enabled) {
    state = state.copyWith(autoCrop: enabled);
  }

  /// Toggles steady-state auto-shutter.
  void setEnableAutoCapture(bool enabled) {
    state = state.copyWith(enableAutoCapture: enabled);
  }

  /// Toggles whether each shot opens the interactive 4-point crop & filter UI.
  void setInteractiveMode(bool enabled) {
    state = state.copyWith(interactiveMode: enabled);
  }
}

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

  /// Replaces an existing page after re-cropping or changing its filter.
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
    if (targetIndex < 0 || targetIndex >= state.length || oldIndex == targetIndex) {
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
