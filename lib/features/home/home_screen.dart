import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/document_controller.dart';
import '../../application/preferences.dart';
import '../../l10n/app_localizations.dart';

/// Landing screen shown while there is no working document.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.onCapture, super.key});
  final Future<void> Function(BuildContext) onCapture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(documentProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'velin',
          style: TextStyle(letterSpacing: -1, fontWeight: FontWeight.w600),
        ),
        actions: [
          PopupMenuButton<ThemeMode>(
            tooltip: text.appearance,
            icon: const Icon(Icons.contrast_outlined),
            onSelected: ref.read(themeModeProvider.notifier).set,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: ThemeMode.system,
                child: Text(text.systemTheme),
              ),
              PopupMenuItem(
                value: ThemeMode.light,
                child: Text(text.lightTheme),
              ),
              PopupMenuItem(value: ThemeMode.dark, child: Text(text.darkTheme)),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: text.language,
            icon: const Icon(Icons.language_outlined),
            onSelected: (value) =>
                ref.read(localeProvider.notifier).set(Locale(value)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'it', child: Text('Italiano')),
              PopupMenuItem(value: 'en', child: Text('English')),
            ],
          ),
          IconButton(
            tooltip: text.licenses,
            icon: const Icon(Icons.info_outline),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: text.appName,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.document_scanner_outlined, size: 48),
                      const SizedBox(height: 32),
                      Text(
                        text.headline,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w400,
                          letterSpacing: -1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(text.intro, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 24),
                      Text(
                        text.prototypeNotice,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (state.importing)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Semantics(liveRegion: true, child: Text(text.importing)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: state.importing
                        ? null
                        : () => onCapture(context),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: Text(text.scan),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: state.importing
                        ? null
                        : ref.read(documentProvider.notifier).importImages,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(text.importImage),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
