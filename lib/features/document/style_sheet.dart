import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/document_controller.dart';
import '../../domain/scan.dart';
import '../../l10n/app_localizations.dart';

String presetLabel(AppLocalizations text, ScanPreset preset) =>
    switch (preset) {
      ScanPreset.original => text.original,
      ScanPreset.natural => text.natural,
      ScanPreset.clean => text.clean,
      ScanPreset.grayscale => text.grayscale,
      ScanPreset.blackAndWhite => text.blackAndWhite,
    };

/// Style choices for one page: preset, shadow reduction, apply to all.
class StyleSheet extends ConsumerStatefulWidget {
  const StyleSheet({required this.pageId, super.key});
  final String pageId;
  @override
  ConsumerState<StyleSheet> createState() => _StyleSheetState();
}

class _StyleSheetState extends ConsumerState<StyleSheet> {
  double? _shadow;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(documentProvider);
    final page = state.document?.page(widget.pageId);
    if (page == null) return const SizedBox(height: 120);
    final controller = ref.read(documentProvider.notifier);
    final recipe = page.recipe;
    final shadow = _shadow ?? recipe.shadowStrength;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                text.style,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final preset in ScanPreset.values)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                selected: recipe.preset == preset,
                title: Text(presetLabel(text, preset)),
                trailing: recipe.preset == preset
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  setState(() => _shadow = null);
                  controller.setPreset(page.id, preset);
                },
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 150),
              child: recipe.preset == ScanPreset.original
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      child: Row(
                        children: [
                          Flexible(child: Text(text.shadows)),
                          Expanded(
                            flex: 2,
                            child: Slider(
                              label: '${(shadow * 100).round()}%',
                              value: shadow,
                              onChanged: (value) =>
                                  setState(() => _shadow = value),
                              onChangeEnd: (value) {
                                controller.setShadow(page.id, value);
                                setState(() => _shadow = null);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (state.pages.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: OutlinedButton.icon(
                  onPressed: () {
                    controller.applyStyleToAll(page.id);
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.done_all),
                  label: Text(text.applyToAll),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
