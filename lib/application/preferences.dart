import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final themeModeProvider = NotifierProvider<ThemePreference, ThemeMode>(
  ThemePreference.new,
);

class ThemePreference extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.system;
  void set(ThemeMode value) => state = value;
}

final localeProvider = NotifierProvider<LocalePreference, Locale?>(
  LocalePreference.new,
);

class LocalePreference extends Notifier<Locale?> {
  @override
  Locale? build() => null;
  void set(Locale? value) => state = value;
}
