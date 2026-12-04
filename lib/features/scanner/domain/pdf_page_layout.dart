/// Page sizing strategy used when assembling scanned photos into a PDF.
enum PdfPageLayout {
  /// Sizes each PDF page to match the scanned photo's aspect ratio edge-to-edge.
  fitImage(
    label: 'Auto Fit',
    description: 'Each page matches the photo aspect ratio',
  ),

  /// Places each photo centered on standard ISO A4 paper (210 × 297 mm).
  a4(
    label: 'A4',
    description: 'Standard A4 (210 × 297 mm)',
  ),

  /// Places each photo centered on US Letter paper (8.5 × 11 in).
  letter(
    label: 'Letter',
    description: 'US Letter (8.5 × 11 in)',
  );

  const PdfPageLayout({
    required this.label,
    required this.description,
  });

  /// Short label displayed in selector chips.
  final String label;

  /// Descriptive summary shown beneath the layout picker.
  final String description;
}
