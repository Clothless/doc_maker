import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:doc_maker/app/app.dart';
import 'package:doc_maker/features/scanner/data/pdf_storage_repository.dart';
import 'package:doc_maker/features/scanner/domain/saved_pdf_document.dart';
import 'package:doc_maker/features/scanner/presentation/providers/scanner_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

class _InMemoryPdfStorageRepository implements PdfStorageRepository {
  final List<SavedPdfDocument> _docs = <SavedPdfDocument>[];

  @override
  Future<List<SavedPdfDocument>> listDocuments() async {
    return List<SavedPdfDocument>.unmodifiable(_docs);
  }

  @override
  Future<SavedPdfDocument> savePdf({
    required String title,
    required Uint8List pdfBytes,
    required int pageCount,
  }) async {
    final cleanTitle = title.trim().isEmpty ? 'Document' : title.trim();
    final doc = SavedPdfDocument(
      fileName: '$cleanTitle.pdf',
      title: cleanTitle,
      filePath: '/memory/$cleanTitle.pdf',
      fileSizeBytes: pdfBytes.lengthInBytes,
      pageCount: pageCount,
      createdAt: DateTime.now(),
    );
    _docs.insert(0, doc);
    return doc;
  }

  @override
  Future<void> deleteDocument(SavedPdfDocument document) async {
    _docs.removeWhere((d) => d.fileName == document.fileName);
  }

  @override
  Future<SavedPdfDocument> renameDocument(
    SavedPdfDocument document,
    String newTitle,
  ) async {
    final index = _docs.indexWhere((d) => d.fileName == document.fileName);
    final updated = document.copyWith(
      title: newTitle,
      fileName: '$newTitle.pdf',
    );
    if (index != -1) {
      _docs[index] = updated;
    }
    return updated;
  }
}

Uint8List _createMinimalPng() {
  final ihdr = ByteData(13)
    ..setUint32(0, 4)
    ..setUint32(4, 6)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);

  final rawRows = BytesBuilder(copy: false);
  for (var y = 0; y < 6; y++) {
    rawRows.addByte(0);
    for (var x = 0; x < 4; x++) {
      rawRows.add(<int>[200, 210, 220, 255]);
    }
  }
  final idat = Uint8List.fromList(zlib.encode(rawRows.takeBytes()));

  final out = BytesBuilder(copy: false)
    ..add(<int>[137, 80, 78, 71, 13, 10, 26, 10]);
  _writeChunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _writeChunk(out, 'IDAT', idat);
  _writeChunk(out, 'IEND', Uint8List(0));
  return out.takeBytes();
}

void _writeChunk(BytesBuilder out, String type, Uint8List data) {
  final len = ByteData(4)..setUint32(0, data.length);
  final typeBytes = ascii.encode(type);
  final crcInput = BytesBuilder(copy: false)
    ..add(typeBytes)
    ..add(data);
  var crcVal = 0xFFFFFFFF;
  for (final b in crcInput.takeBytes()) {
    crcVal ^= b;
    for (var i = 0; i < 8; i++) {
      crcVal = (crcVal & 1) != 0 ? (crcVal >>> 1) ^ 0xEDB88320 : (crcVal >>> 1);
    }
  }
  crcVal ^= 0xFFFFFFFF;
  final crc = ByteData(4)..setUint32(0, crcVal);

  out
    ..add(len.buffer.asUint8List())
    ..add(typeBytes)
    ..add(data)
    ..add(crc.buffer.asUint8List());
}

ScannedDocument _fakeScannedDocument(Uint8List pngBytes) {
  return ScannedDocument(
    bytes: pngBytes,
    width: 4,
    height: 6,
    appliedQuad: NormalizedQuad.fullFrame,
    appliedFilter: ScanFilterType.enhanced,
    documentType: DocumentType.document,
  );
}

void main() {
  late Uint8List pngBytes;

  setUp(() {
    pngBytes = _createMinimalPng();
  });

  Widget buildTestApp({
    Future<ScannedDocument?> Function(BuildContext, ScannerConfig)? onScan,
  }) {
    return ProviderScope(
      overrides: <Override>[
        pdfStorageRepositoryProvider.overrideWithValue(
          _InMemoryPdfStorageRepository(),
        ),
      ],
      child: DocMakerApp(scanDocument: onScan),
    );
  }

  testWidgets('renders empty state and switches to My PDFs tab',
      (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.text('Scan Pages into a PDF'), findsOneWidget);
    expect(find.text('Scan First Page'), findsOneWidget);

    await tester.tap(find.text('My PDFs'));
    await tester.pumpAndSettle();

    expect(find.text('No PDFs Yet'), findsOneWidget);
  });

  testWidgets('scans multiple pages, removes a page, and saves a PDF',
      (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        onScan: (_, __) async => _fakeScannedDocument(pngBytes),
      ),
    );
    await tester.pumpAndSettle();

    // Scan first page
    await tester.tap(find.text('Scan First Page'));
    await tester.pumpAndSettle();

    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Create PDF (1)'), findsOneWidget);

    // Scan second page
    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();

    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.text('Create PDF (2)'), findsOneWidget);

    // Scan third page and then delete it
    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();
    expect(find.text('Create PDF (3)'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove page 3'));
    await tester.pumpAndSettle();
    expect(find.text('Create PDF (2)'), findsOneWidget);

    // Open Create PDF sheet
    await tester.tap(find.text('Create PDF (2)'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Contract_Scan');
    await tester.tap(find.text('Save PDF (2 pages)'));
    await tester.pump();
    // Allow Isolate.run in PdfGeneratorService to finish outside FakeAsync.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();

    // Success dialog appears
    expect(find.text('PDF Created'), findsOneWidget);

    await tester.tap(find.text('View in My PDFs'));
    await tester.pumpAndSettle();

    // Saved PDF is listed in My PDFs tab and draft is cleared
    expect(find.text('Contract_Scan.pdf'), findsOneWidget);
    expect(find.textContaining('2 pages'), findsOneWidget);
  });
}
