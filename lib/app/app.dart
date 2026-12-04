import 'package:flutter/material.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../features/scanner/presentation/screens/home_screen.dart';
import 'theme.dart';

/// Root widget for the DocMaker application.
class DocMakerApp extends StatelessWidget {
  /// Creates [DocMakerApp].
  ///
  /// [scanDocument] can be injected in tests to simulate camera captures.
  const DocMakerApp({
    super.key,
    this.scanDocument,
  });

  /// Optional custom scanner launcher; defaults to [SmartDocScanner.scan].
  final Future<ScannedDocument?> Function(
    BuildContext context,
    ScannerConfig config,
  )? scanDocument;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocMaker',
      debugShowCheckedModeBanner: false,
      theme: DocMakerTheme.light,
      darkTheme: DocMakerTheme.dark,
      themeMode: ThemeMode.system,
      home: HomeScreen(scanDocument: scanDocument),
    );
  }
}
