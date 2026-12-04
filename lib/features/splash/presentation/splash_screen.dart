import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/doc_maker_logo.dart';
import '../../scanner/presentation/providers/scanner_providers.dart';
import '../../scanner/presentation/screens/home_screen.dart';

/// Branded launch transition screen that preloads saved PDFs and smoothly
/// reveals [HomeScreen].
class SplashScreen extends ConsumerStatefulWidget {
  /// Creates a [SplashScreen].
  const SplashScreen({
    super.key,
    this.minimumDisplayDuration = const Duration(milliseconds: 950),
    this.scanDocument,
  });

  /// Minimum time the splash stays visible before fading into [HomeScreen].
  final Duration minimumDisplayDuration;

  /// Optional scanner launcher override forwarded to [HomeScreen].
  final ScanDocumentCallback? scanDocument;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beamController;
  late final Animation<double> _beamPosition;

  @override
  void initState() {
    super.initState();
    _beamController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _beamPosition = Tween<double>(begin: 0.24, end: 0.78).animate(
      CurvedAnimation(parent: _beamController, curve: Curves.easeInOut),
    );

    if (widget.minimumDisplayDuration > Duration.zero) {
      _beamController.repeat(reverse: true);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _warmUpAndNavigate());
  }

  Future<void> _preloadSavedPdfs() async {
    try {
      await ref.read(savedPdfsProvider.future);
    } catch (_) {
      // Errors are surfaced cleanly inside the My PDFs tab.
    }
  }

  Future<void> _warmUpAndNavigate() async {
    await Future.wait<void>(<Future<void>>[
      _preloadSavedPdfs(),
      if (widget.minimumDisplayDuration > Duration.zero)
        Future<void>.delayed(widget.minimumDisplayDuration),
    ]);

    if (!mounted) return;
    _beamController.stop();
    await Navigator.of(context).pushReplacement<void, void>(
      PageRouteBuilder<void>(
        transitionDuration: widget.minimumDisplayDuration > Duration.zero
            ? const Duration(milliseconds: 350)
            : Duration.zero,
        pageBuilder: (_, __, ___) =>
            HomeScreen(scanDocument: widget.scanDocument),
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _beamController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: DocMakerTheme.darkOverlayStyle,
      child: Scaffold(
        backgroundColor: DocMakerColors.midnightInk,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
                    minWidth: double.infinity,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _beamPosition,
                        builder: (context, _) {
                          return DocMakerLogo(
                            size: 108,
                            scanProgress: _beamPosition.value,
                            borderRadius: 28,
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'DocMaker',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scan. Stack. Share PDF.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: DocMakerColors.laserGlow.withAlpha(220),
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
