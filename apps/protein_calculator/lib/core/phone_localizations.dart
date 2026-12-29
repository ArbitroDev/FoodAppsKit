import 'dart:ui';

import 'package:protein_calculator/app.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

/// Texts in the language of the phone, for what shows outside the screens
/// of the app: the notifications, the watch.
AppLocalizations phoneLocalizations() => lookupAppLocalizations(
  resolveLocale(
    PlatformDispatcher.instance.locales,
    AppLocalizations.supportedLocales,
  ),
);
