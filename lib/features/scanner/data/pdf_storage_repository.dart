import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../domain/saved_pdf_document.dart';

/// Persistence contract for storing, listing, renaming, and deleting PDFs.
abstract class PdfStorageRepository {
  /// Returns all saved PDF documents ordered newest-first.
  Future<List<SavedPdfDocument>> listDocuments();

  /// Writes [pdfBytes] to disk under a safe filename derived from [title].
  Future<SavedPdfDocument> savePdf({
    required String title,
    required Uint8List pdfBytes,
    required int pageCount,
  });

  /// Deletes [document] from disk and removes its index entry.
  Future<void> deleteDocument(SavedPdfDocument document);

  /// Renames [document] to [newTitle], updating both its file and metadata.
  Future<SavedPdfDocument> renameDocument(
    SavedPdfDocument document,
    String newTitle,
  );
}

/// Local filesystem implementation backed by `path_provider` and `index.json`.
class LocalPdfStorageRepository implements PdfStorageRepository {
  /// Creates a [LocalPdfStorageRepository].
  ///
  /// Supply [directoryProvider] in tests to isolate writes to a temporary directory.
  LocalPdfStorageRepository({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider =
            directoryProvider ?? getApplicationDocumentsDirectory;

  static const String _folderName = 'doc_maker_pdfs';
  static const String _indexFileName = 'index.json';

  final Future<Directory> Function() _directoryProvider;

  Future<Directory> _ensureStorageDirectory() async {
    final baseDir = await _directoryProvider();
    final targetDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}$_folderName',
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir;
  }

  File _indexFile(Directory dir) =>
      File('${dir.path}${Platform.pathSeparator}$_indexFileName');

  Future<Map<String, Map<String, dynamic>>> _readIndex(Directory dir) async {
    final file = _indexFile(dir);
    if (!await file.exists()) {
      return <String, Map<String, dynamic>>{};
    }

    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        return <String, Map<String, dynamic>>{};
      }

      final result = <String, Map<String, dynamic>>{};
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final fileName = item['fileName'] as String?;
          if (fileName != null && fileName.isNotEmpty) {
            result[fileName] = item;
          }
        }
      }
      return result;
    } catch (_) {
      return <String, Map<String, dynamic>>{};
    }
  }

  Future<void> _writeIndex(
    Directory dir,
    Iterable<SavedPdfDocument> documents,
  ) async {
    final file = _indexFile(dir);
    final payload = documents.map((doc) => doc.toJson()).toList();
    await file.writeAsString(jsonEncode(payload), flush: true);
  }

  @override
  Future<List<SavedPdfDocument>> listDocuments() async {
    final dir = await _ensureStorageDirectory();
    final indexMap = await _readIndex(dir);
    final entities = await dir.list().toList();

    final documents = <SavedPdfDocument>[];
    for (final entity in entities) {
      if (entity is! File) continue;
      final fileName = _basename(entity.path);
      if (!fileName.toLowerCase().endsWith('.pdf')) continue;

      final stat = await entity.stat();
      final meta = indexMap[fileName];
      if (meta != null) {
        documents.add(
          SavedPdfDocument.fromJson(
            meta,
            filePath: entity.path,
            fileSizeBytes: stat.size,
          ),
        );
      } else {
        final fallbackTitle = fileName.substring(0, fileName.length - 4);
        documents.add(
          SavedPdfDocument(
            fileName: fileName,
            title: fallbackTitle,
            filePath: entity.path,
            fileSizeBytes: stat.size,
            createdAt: stat.modified,
          ),
        );
      }
    }

    documents.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Prune stale index entries for files deleted externally.
    if (indexMap.length != documents.length ||
        !documents.every((doc) => indexMap.containsKey(doc.fileName))) {
      await _writeIndex(dir, documents);
    }

    return documents;
  }

  @override
  Future<SavedPdfDocument> savePdf({
    required String title,
    required Uint8List pdfBytes,
    required int pageCount,
  }) async {
    final dir = await _ensureStorageDirectory();
    final cleanTitle = _normalizeTitle(title);
    final fileName = await _resolveUniqueFileName(dir, cleanTitle);
    final filePath = '${dir.path}${Platform.pathSeparator}$fileName';

    final file = File(filePath);
    await file.writeAsBytes(pdfBytes, flush: true);

    final created = SavedPdfDocument(
      fileName: fileName,
      title: cleanTitle,
      filePath: filePath,
      fileSizeBytes: pdfBytes.lengthInBytes,
      pageCount: pageCount,
      createdAt: DateTime.now(),
    );

    final existing = await listDocuments();
    final updated = <SavedPdfDocument>[
      created,
      ...existing.where((d) => d.fileName != fileName),
    ];
    await _writeIndex(dir, updated);

    return created;
  }

  @override
  Future<void> deleteDocument(SavedPdfDocument document) async {
    final dir = await _ensureStorageDirectory();
    final file = File(document.filePath);
    if (await file.exists()) {
      await file.delete();
    }

    final existing = await listDocuments();
    final remaining =
        existing.where((d) => d.fileName != document.fileName).toList();
    await _writeIndex(dir, remaining);
  }

  @override
  Future<SavedPdfDocument> renameDocument(
    SavedPdfDocument document,
    String newTitle,
  ) async {
    final dir = await _ensureStorageDirectory();
    final cleanTitle = _normalizeTitle(newTitle);
    if (cleanTitle == document.title) {
      return document;
    }

    final newFileName = await _resolveUniqueFileName(
      dir,
      cleanTitle,
      ignoreFileName: document.fileName,
    );
    final newPath = '${dir.path}${Platform.pathSeparator}$newFileName';

    final sourceFile = File(document.filePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('PDF file not found', document.filePath);
    }

    final renamedFile = await sourceFile.rename(newPath);
    final stat = await renamedFile.stat();

    final updatedDoc = document.copyWith(
      fileName: newFileName,
      title: cleanTitle,
      filePath: renamedFile.path,
      fileSizeBytes: stat.size,
    );

    final existing = await listDocuments();
    final updatedList = <SavedPdfDocument>[
      for (final item in existing)
        if (item.fileName == document.fileName || item.fileName == newFileName)
          if (item.fileName == newFileName) updatedDoc else item
        else
          item,
    ];
    if (!updatedList.any((d) => d.fileName == newFileName)) {
      updatedList.insert(0, updatedDoc);
    }
    await _writeIndex(dir, updatedList);

    return updatedDoc;
  }

  String _normalizeTitle(String rawTitle) {
    final trimmed = rawTitle.trim();
    if (trimmed.isEmpty) {
      return 'Document';
    }
    if (trimmed.toLowerCase().endsWith('.pdf')) {
      final stripped = trimmed.substring(0, trimmed.length - 4).trim();
      return stripped.isEmpty ? 'Document' : stripped;
    }
    return trimmed;
  }

  String _sanitizeFileBaseName(String title) {
    final sanitized = title
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return sanitized.isEmpty ? 'Document' : sanitized;
  }

  Future<String> _resolveUniqueFileName(
    Directory dir,
    String title, {
    String? ignoreFileName,
  }) async {
    final base = _sanitizeFileBaseName(title);
    var candidate = '$base.pdf';
    var suffix = 1;

    while (candidate != ignoreFileName &&
        await File('${dir.path}${Platform.pathSeparator}$candidate').exists()) {
      candidate = '${base}_$suffix.pdf';
      suffix++;
    }
    return candidate;
  }

  String _basename(String path) {
    final idx = path.lastIndexOf(RegExp(r'[/\\]'));
    return idx == -1 ? path : path.substring(idx + 1);
  }
}
