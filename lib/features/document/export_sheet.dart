import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/document_controller.dart';
import '../../domain/scan.dart';
import '../../l10n/app_localizations.dart';

final class ExportRequest {
  const ExportRequest({
    required this.name,
    required this.options,
    required this.share,
    this.review = false,
  });
  const ExportRequest.review()
    : name = '',
      options = const ExportOptions(),
      share = false,
      review = true;
  final String name;
  final ExportOptions options;
  final bool share;

  /// The user chose to check unreviewed edges instead of exporting.
  final bool review;
}

class ExportSheet extends StatefulWidget {
  const ExportSheet({
    required this.initialName,
    required this.unreviewed,
    super.key,
  });
  final String initialName;
  final int unreviewed;
  @override
  State<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<ExportSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );
  PdfPaper _paper = PdfPaper.document;
  PdfProfile _profile = PdfProfile.balanced;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _finish({required bool share}) {
    final name = _name.text.trim();
    Navigator.of(context).pop(
      ExportRequest(
        name: name.isEmpty ? widget.initialName : name,
        options: ExportOptions(paper: _paper, profile: _profile),
        share: share,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text.export, style: theme.textTheme.titleLarge),
              const SizedBox(height: 20),
              TextField(
                controller: _name,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: text.fileName,
                  suffixText: '.pdf',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              Text(text.paper, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<PdfPaper>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: PdfPaper.document,
                    label: Text(text.paperDocument),
                  ),
                  ButtonSegment(value: PdfPaper.a4, label: Text(text.paperA4)),
                  ButtonSegment(
                    value: PdfPaper.letter,
                    label: Text(text.paperLetter),
                  ),
                ],
                selected: {_paper},
                onSelectionChanged: (value) =>
                    setState(() => _paper = value.single),
              ),
              const SizedBox(height: 20),
              Text(text.quality, style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              SegmentedButton<PdfProfile>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: PdfProfile.compact,
                    label: Text(text.qualityCompact),
                  ),
                  ButtonSegment(
                    value: PdfProfile.balanced,
                    label: Text(text.qualityBalanced),
                  ),
                  ButtonSegment(
                    value: PdfProfile.high,
                    label: Text(text.qualityHigh),
                  ),
                ],
                selected: {_profile},
                onSelectionChanged: (value) =>
                    setState(() => _profile = value.single),
              ),
              if (widget.unreviewed > 0) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(Icons.info_outline, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        text.unreviewed(widget.unreviewed),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(const ExportRequest.review()),
                      child: Text(text.review),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _finish(share: true),
                      icon: const Icon(Icons.ios_share),
                      label: Text(text.share),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _finish(share: false),
                      icon: const Icon(Icons.save_alt),
                      label: Text(text.save),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ExportProgressDialog extends ConsumerWidget {
  const ExportProgressDialog({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final progress = ref.watch(documentProvider.select((s) => s.export));
    final done = progress?.done ?? 0;
    final total = progress?.total ?? 1;
    final writing = done >= total;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                writing ? text.writingPdf : text.exportingPage(done + 1, total),
              ),
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: writing ? null : done / total),
          ],
        ),
        actions: [
          TextButton(
            onPressed: writing
                ? null
                : ref.read(documentProvider.notifier).cancelExport,
            child: Text(text.cancel),
          ),
        ],
      ),
    );
  }
}
