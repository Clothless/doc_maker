import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_doc_scanner/smart_doc_scanner.dart';

import '../providers/scanner_providers.dart';

/// Bottom sheet allowing the user to configure [SmartDocScanner] behavior.
class ScannerSettingsSheet extends ConsumerWidget {
  /// Creates a [ScannerSettingsSheet].
  const ScannerSettingsSheet({super.key});

  /// Shows the [ScannerSettingsSheet] as a modal bottom sheet.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const ScannerSettingsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(scannerPreferencesProvider);
    final notifier = ref.read(scannerPreferencesProvider.notifier);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Scanner Settings',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose how each camera photo is captured and enhanced.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Document Type',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DocumentType.values.map((type) {
              return ChoiceChip(
                label: Text(type.label),
                selected: prefs.documentType == type,
                onSelected: (_) => notifier.setDocumentType(type),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Text(
            'Default Filter',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ScanFilterType.values.map((filter) {
              return ChoiceChip(
                label: Text(filter.label),
                selected: prefs.defaultFilter == filter,
                onSelected: (_) => notifier.setDefaultFilter(filter),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-Crop Edges'),
            subtitle: const Text(
              'Automatically detect corners and flatten perspective',
            ),
            value: prefs.autoCrop,
            onChanged: notifier.setAutoCrop,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-Shutter'),
            subtitle: const Text(
              'Capture automatically when the document is held steady',
            ),
            value: prefs.enableAutoCapture,
            onChanged: notifier.setEnableAutoCapture,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Interactive Crop & Filter Studio'),
            subtitle: const Text(
              'Review 4-point corners and filters right after each shot',
            ),
            value: prefs.interactiveMode,
            onChanged: notifier.setInteractiveMode,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}
