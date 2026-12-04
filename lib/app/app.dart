import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../features/scanner/presentation/screens/home_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import 'theme.dart';

/// Root widget for the DocMaker application.
class DocMakerApp extends StatelessWidget {
  /// Creates [DocMakerApp].
  ///
  /// [scanDocument] can be injected in tests to simulate camera captures.
  /// Set [skipSplash] to `true` in widget tests that start directly on [HomeScreen].
  const DocMakerApp({
    super.key,
    this.scanDocument,
    this.skipSplash = false,
    this.splashDuration = const Duration(milliseconds: 950),
  });

  /// Optional custom scanner launcher; defaults to [SmartDocScanner.scan].
  final Future<ScannedDocument?> Function(
    BuildContext context,
    ScannerConfig config,
  )? scanDocument;

  /// Whether to bypass [SplashScreen] and open [HomeScreen] directly.
  final bool skipSplash;

  /// Minimum display time for [SplashScreen] when [skipSplash] is `false`.
  final Duration splashDuration;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DocMaker',
      debugShowCheckedModeBanner: false,
      theme: DocMakerTheme.light,
      darkTheme: DocMakerTheme.dark,
      themeMode: ThemeMode.system,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: isDark
              ? DocMakerTheme.darkOverlayStyle
              : DocMakerTheme.lightOverlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: skipSplash
          ? HomeScreen(scanDocument: scanDocument)
          : SplashScreen(
              minimumDisplayDuration: splashDuration,
              scanDocument: scanDocument,
            ),
    );
  }
}
