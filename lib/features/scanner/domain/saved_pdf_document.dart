/// Metadata describing a generated PDF document stored on disk.
class SavedPdfDocument {
  /// Creates a [SavedPdfDocument].
  const SavedPdfDocument({
    required this.fileName,
    required this.title,
    required this.filePath,
    required this.fileSizeBytes,
    required this.createdAt,
    this.pageCount,
  });

  /// Deserializes metadata from a JSON map stored in `index.json`.
  factory SavedPdfDocument.fromJson(
    Map<String, dynamic> json, {
    required String filePath,
    required int fileSizeBytes,
  }) {
    return SavedPdfDocument(
      fileName: json['fileName'] as String? ?? '',
      title: json['title'] as String? ?? 'Document',
      filePath: filePath,
      fileSizeBytes: fileSizeBytes,
      pageCount: (json['pageCount'] as num?)?.toInt(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  /// Actual filename on disk (including `.pdf` extension).
  final String fileName;

  /// User-facing document title.
  final String title;

  /// Absolute path to the saved `.pdf` file.
  final String filePath;

  /// Size of the `.pdf` file in bytes.
  final int fileSizeBytes;

  /// Number of pages in the PDF, if recorded in the index.
  final int? pageCount;

  /// Creation timestamp.
  final DateTime createdAt;

  /// Human-readable file size string (KB or MB).
  String get formattedSize {
    if (fileSizeBytes < 1024 * 1024) {
      final kb = fileSizeBytes / 1024;
      return '${kb < 1 && fileSizeBytes > 0 ? '<1' : kb.toStringAsFixed(0)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  /// Serializes persistent fields to JSON for `index.json`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'fileName': fileName,
      'title': title,
      'pageCount': pageCount,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// Returns a copy with overridden fields.
  SavedPdfDocument copyWith({
    String? fileName,
    String? title,
    String? filePath,
    int? fileSizeBytes,
    int? pageCount,
    DateTime? createdAt,
  }) {
    return SavedPdfDocument(
      fileName: fileName ?? this.fileName,
      title: title ?? this.title,
      filePath: filePath ?? this.filePath,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      pageCount: pageCount ?? this.pageCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
