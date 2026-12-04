import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:doc_maker/features/scanner/data/pdf_generator_service.dart';
import 'package:doc_maker/features/scanner/domain/pdf_page_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds a minimal valid uncompressed/zlib-compressed RGBA PNG of [width]x[height].
Uint8List createTestPng({required int width, required int height}) {
  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6) // color type RGBA
    ..setUint8(10, 0) // compression
    ..setUint8(11, 0) // filter
    ..setUint8(12, 0); // interlace

  final rawRows = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    rawRows.addByte(0); // filter type 0
    for (var x = 0; x < width; x++) {
      rawRows.add(<int>[32, 128, 120, 255]); // opaque teal pixel
    }
  }
  final idat = Uint8List.fromList(zlib.encode(rawRows.takeBytes()));

  final out = BytesBuilder(copy: false)
    ..add(<int>[137, 80, 78, 71, 13, 10, 26, 10]); // PNG signature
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
  final crc = ByteData(4)..setUint32(0, _crc32(crcInput.takeBytes()));

  out
    ..add(len.buffer.asUint8List())
    ..add(typeBytes)
    ..add(data)
    ..add(crc.buffer.asUint8List());
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final b in bytes) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : (crc >>> 1);
    }
  }
  return crc ^ 0xFFFFFFFF;
}

int _countPdfPages(Uint8List pdfBytes) {
  final text = latin1.decode(pdfBytes, allowInvalid: true);
  // Matches `/Type /Page` (not `/Type /Pages`).
  return RegExp(r'/Type\s*/Page(?![a-zA-Z])').allMatches(text).length;
}

void main() {
  const service = PdfGeneratorService();

  test('throws ArgumentError when pageImages is empty', () async {
    await expectLater(
      () => service.buildPdf(pageImages: const <Uint8List>[]),
      throwsArgumentError,
    );
  });

  test('throws FormatException when any page image has empty bytes', () async {
    await expectLater(
      () => service.buildPdf(pageImages: <Uint8List>[Uint8List(0)]),
      throwsFormatException,
    );
  });

  test('builds a single-page PDF with valid header and page count', () async {
    final page1 = createTestPng(width: 40, height: 60);

    final pdfBytes = await service.buildPdf(
      pageImages: <Uint8List>[page1],
      layout: PdfPageLayout.fitImage,
      title: 'Single Page',
    );

    expect(ascii.decode(pdfBytes.sublist(0, 5)), '%PDF-');
    expect(_countPdfPages(pdfBytes), 1);
  });

  test('builds a multi-page PDF where each photo becomes one page', () async {
    final images = <Uint8List>[
      createTestPng(width: 40, height: 60),
      createTestPng(width: 60, height: 40),
      createTestPng(width: 50, height: 50),
    ];

    for (final layout in PdfPageLayout.values) {
      final pdfBytes = await service.buildPdf(
        pageImages: images,
        layout: layout,
        title: 'Multi_${layout.name}',
      );

      expect(ascii.decode(pdfBytes.sublist(0, 5)), '%PDF-');
      expect(
        _countPdfPages(pdfBytes),
        images.length,
        reason: 'Layout ${layout.name} should emit exactly 3 PDF pages',
      );
    }
  });
}
