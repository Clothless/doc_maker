import 'dart:io';
import 'dart:typed_data';

import 'package:doc_maker/features/scanner/data/pdf_storage_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempRoot;
  late LocalPdfStorageRepository repository;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('doc_maker_repo_test_');
    repository = LocalPdfStorageRepository(
      directoryProvider: () async => tempRoot,
    );
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('saves, lists newest-first, deduplicates, renames, and deletes PDFs',
      () async {
    final sampleBytes = Uint8List.fromList(<int>[37, 80, 68, 70, 45, 49, 46, 52]);

    expect(await repository.listDocuments(), isEmpty);

    final first = await repository.savePdf(
      title: 'Invoice 2026',
      pdfBytes: sampleBytes,
      pageCount: 2,
    );
    expect(first.fileName, 'Invoice_2026.pdf');
    expect(first.pageCount, 2);
    expect(await File(first.filePath).exists(), isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 20));

    final duplicate = await repository.savePdf(
      title: 'Invoice 2026',
      pdfBytes: sampleBytes,
      pageCount: 3,
    );
    expect(duplicate.fileName, 'Invoice_2026_1.pdf');
    expect(duplicate.pageCount, 3);

    final listed = await repository.listDocuments();
    expect(listed.length, 2);
    expect(listed.first.fileName, 'Invoice_2026_1.pdf');
    expect(listed.last.fileName, 'Invoice_2026.pdf');

    final renamed = await repository.renameDocument(first, 'Tax Receipt');
    expect(renamed.title, 'Tax Receipt');
    expect(renamed.fileName, 'Tax_Receipt.pdf');
    expect(renamed.pageCount, 2);
    expect(await File(first.filePath).exists(), isFalse);
    expect(await File(renamed.filePath).exists(), isTrue);

    await repository.deleteDocument(renamed);
    final remaining = await repository.listDocuments();
    expect(remaining.length, 1);
    expect(remaining.single.fileName, 'Invoice_2026_1.pdf');
  });
}
