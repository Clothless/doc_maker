import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:doc_maker/app/app.dart';
import 'package:doc_maker/features/scanner/data/pdf_share_service.dart';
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

class _FakePdfShareService implements PdfShareService {
  SavedPdfDocument? lastSharedDocument;
  Rect? lastShareOrigin;
  SavedPdfDocument? lastOpenedDocument;
  PdfOpenOutcome nextOpenOutcome = const PdfOpenOutcome(
    status: PdfOpenStatus.opened,
  );

  @override
  Future<PdfOpenOutcome> openPdf(SavedPdfDocument document) async {
    lastOpenedDocument = document;
    return nextOpenOutcome;
  }

  @override
  Future<void> sharePdf(
    SavedPdfDocument document, {
    Rect? sharePositionOrigin,
  }) async {
    lastSharedDocument = document;
    lastShareOrigin = sharePositionOrigin;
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

ScannedDocument _fakeScannedDocument(
  Uint8List pngBytes, {
  int width = 4,
  int height = 6,
}) {
  return ScannedDocument(
    bytes: pngBytes,
    width: width,
    height: height,
    appliedQuad: NormalizedQuad.fullFrame,
    appliedFilter: ScanFilterType.enhanced,
    documentType: DocumentType.auto,
  );
}

void main() {
  late Uint8List pngBytes;
  late _FakePdfShareService fakeShareService;

  setUp(() {
    pngBytes = _createMinimalPng();
    fakeShareService = _FakePdfShareService();
  });

  Widget buildTestApp({
    Future<ScannedDocument?> Function(BuildContext, ScannerConfig)? onScan,
    bool skipSplash = true,
    Duration splashDuration = Duration.zero,
  }) {
    return ProviderScope(
      overrides: <Override>[
        pdfStorageRepositoryProvider.overrideWithValue(
          _InMemoryPdfStorageRepository(),
        ),
        pdfShareServiceProvider.overrideWithValue(fakeShareService),
      ],
      child: DocMakerApp(
        scanDocument: onScan,
        skipSplash: skipSplash,
        splashDuration: splashDuration,
      ),
    );
  }

  testWidgets('displays SplashScreen branding and transitions to HomeScreen',
      (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        skipSplash: false,
        splashDuration: Duration.zero,
      ),
    );

    expect(find.text('DocMaker'), findsOneWidget);
    expect(find.text('Scan. Stack. Share PDF.'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(find.text('Turn pages into a PDF'), findsOneWidget);
    expect(find.text('Scan First Page'), findsOneWidget);
  });

  testWidgets('uses auto-detect + auto-crop only without mode settings UI',
      (tester) async {
    ScannerConfig? capturedConfig;

    await tester.pumpWidget(
      buildTestApp(
        onScan: (_, config) async {
          capturedConfig = config;
          return _fakeScannedDocument(pngBytes);
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.text('Scanner Settings'), findsNothing);

    await tester.tap(find.text('Scan First Page'));
    await tester.pumpAndSettle();

    expect(capturedConfig, isNotNull);
    expect(capturedConfig!.autoCrop, isTrue);
    expect(capturedConfig!.enableAutoCapture, isTrue);
    expect(capturedConfig!.showPerspectiveCrop, isFalse);
    expect(capturedConfig!.showPreview, isFalse);
  });

  testWidgets('scans multiple pages, saves PDF, and shares from My PDFs',
      (tester) async {
    await tester.pumpWidget(
      buildTestApp(
        onScan: (_, __) async => _fakeScannedDocument(pngBytes),
      ),
    );
    await tester.pumpAndSettle();

    // Scan 3 pages and delete the 3rd
    await tester.tap(find.text('Scan First Page'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();
    expect(find.text('Create PDF (3)'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove page 3'));
    await tester.pumpAndSettle();
    expect(find.text('Create PDF (2)'), findsOneWidget);

    // Save PDF
    await tester.tap(find.text('Create PDF (2)'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Contract_Scan');
    await tester.tap(find.text('Save PDF (2 pages)'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();

    expect(find.text('PDF Created'), findsOneWidget);

    await tester.tap(find.text('View in My PDFs'));
    await tester.pumpAndSettle();

    expect(find.text('Contract_Scan.pdf'), findsOneWidget);
    expect(find.textContaining('2 pages'), findsOneWidget);

    await tester.tap(find.byTooltip('Share Contract_Scan.pdf'));
    await tester.pumpAndSettle();

    expect(fakeShareService.lastSharedDocument?.title, 'Contract_Scan');
    expect(fakeShareService.lastShareOrigin, isNotNull);
  });

  testWidgets(
      'has zero overflow and respects large viewPadding on compact 320x568 viewport',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 48);
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 48);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      buildTestApp(
        onScan: (_, __) async => _fakeScannedDocument(pngBytes),
      ),
    );
    await tester.pumpAndSettle();
    final initialEx = tester.takeException();
    expect(initialEx, isNull, reason: initialEx?.toString());

    // Scan 2 pages and ensure sticky action bar & NavigationBar don't overflow
    // and remain clear of the 48px bottom viewPadding.
    await tester.ensureVisible(find.text('Scan First Page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan First Page'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final createRect = tester.getRect(find.text('Create PDF (2)'));
    expect(createRect.bottom, lessThanOrEqualTo(568 - 48));

    // Open Create PDF bottom sheet under tight viewport & font scale
    await tester.tap(find.text('Create PDF (2)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Close sheet and check My PDFs empty view under tight viewport
    await tester.tapAt(const Offset(160, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.text('My PDFs'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides handle for single page and reorders pages via drag handle',
      (tester) async {
    var scanCount = 0;

    await tester.pumpWidget(
      buildTestApp(
        onScan: (_, __) async {
          scanCount++;
          return scanCount == 1
              ? _fakeScannedDocument(pngBytes, width: 4, height: 6)
              : _fakeScannedDocument(pngBytes, width: 8, height: 12);
        },
      ),
    );
    await tester.pumpAndSettle();

    // Single page: drag handle is hidden.
    await tester.tap(find.text('Scan First Page'));
    await tester.pumpAndSettle();

    expect(find.text('1 page • Add another page to reorder'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator_rounded), findsNothing);

    // Second page added: drag handles appear.
    await tester.tap(find.text('Add Page'));
    await tester.pumpAndSettle();

    expect(find.text('2 pages • Drag handle or hold to reorder'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator_rounded), findsNWidgets(2));

    // Before dragging: 4x6 is above 8x12.
    expect(
      tester.getTopLeft(find.textContaining('4 × 6 px')).dy,
      lessThan(tester.getTopLeft(find.textContaining('8 × 12 px')).dy),
    );

    // Drag page 1's handle smoothly downward past page 2.
    final handle1 = find.byIcon(Icons.drag_indicator_rounded).first;
    final gesture = await tester.startGesture(tester.getCenter(handle1));
    await tester.pump();
    for (var step = 0; step < 12; step++) {
      await gesture.moveBy(const Offset(0, 14));
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('Moving Page 1 — drop to place'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();

    // After dragging: 8x12 is now Page 1 (above 4x6).
    expect(
      tester.getTopLeft(find.textContaining('8 × 12 px')).dy,
      lessThan(tester.getTopLeft(find.textContaining('4 × 6 px')).dy),
    );
  });
}
