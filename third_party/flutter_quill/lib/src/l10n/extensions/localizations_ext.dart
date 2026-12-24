import 'package:flutter/widgets.dart'
    show BuildContext, Locale, Localizations;

import '../generated/quill_localizations.dart';

extension LocalizationsExt on BuildContext {
  /// The [FlutterQuillLocalizations] of this context.
  ///
  /// `loc` is short for `localizations`
  ///
  /// zcrud : sans le délégué, les traductions livrées avec ce paquet dans la
  /// langue ambiante, sinon l'anglais. L'original lève. Or les dialogues et les
  /// menus partent du navigateur racine : un délégué posé autour de l'éditeur
  /// seul ne les atteint pas.
  FlutterQuillLocalizations get loc {
    return FlutterQuillLocalizations.of(this) ?? _livrees(this);
  }
}

FlutterQuillLocalizations _livrees(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  return lookupFlutterQuillLocalizations(
    locale != null && FlutterQuillLocalizations.delegate.isSupported(locale)
        ? locale
        : const Locale('en'),
  );
}
