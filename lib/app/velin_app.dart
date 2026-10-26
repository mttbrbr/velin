import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/document_controller.dart';
import '../application/preferences.dart';
import '../design_system/failure_text.dart';
import '../design_system/velin_theme.dart';
import '../features/capture/capture_screen.dart';
import '../features/crop/crop_screen.dart';
import '../features/document/document_screen.dart';
import '../features/home/home_screen.dart';
import '../l10n/app_localizations.dart';

class VelinApp extends ConsumerWidget {
  const VelinApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    debugShowCheckedModeBanner: false,
    onGenerateTitle: (context) => AppLocalizations.of(context).appName,
    theme: velinTheme(Brightness.light),
    darkTheme: velinTheme(Brightness.dark),
    themeMode: ref.watch(themeModeProvider),
    locale: ref.watch(localeProvider),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => _FailureReporter(child: child!),
    home: const _Root(),
  );
}

Future<void> _openCamera(BuildContext context) =>
    Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const CaptureScreen()));

class _Root extends ConsumerWidget {
  const _Root();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(documentProvider);
    if (state.restoring) {
      return Scaffold(
        body: Center(
          child: Semantics(
            label: AppLocalizations.of(context).loading,
            child: const CircularProgressIndicator(),
          ),
        ),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: state.pages.isEmpty
          ? const HomeScreen(key: ValueKey('home'), onCapture: _openCamera)
          : DocumentScreen(
              key: const ValueKey('document'),
              onCapture: _openCamera,
              onCrop: (context, pageId) => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => CropScreen(pageId: pageId)),
              ),
            ),
    );
  }
}

/// Reports document failures once each, wherever the user is.
class _FailureReporter extends ConsumerWidget {
  const _FailureReporter({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(documentProvider, (previous, next) {
      final failure = next.failure;
      if (failure == null || previous?.failureId == next.failureId) return;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(failureText(AppLocalizations.of(context), failure)),
          ),
        );
    });
    return child;
  }
}
