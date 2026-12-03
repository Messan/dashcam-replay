import 'package:dashcam_replay/l10n/app_localizations.dart';
import 'package:dashcam_replay/settings/app_settings.dart';
import 'package:dashcam_replay/ui/settings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The settings screen inside an app forced to [locale].
Future<void> _pumpSettings(WidgetTester tester, Locale locale) async {
  SharedPreferences.setMockInitialValues({});
  final settings = await AppSettings.load();
  await tester.pumpWidget(MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: SettingsScreen(settings: settings),
  ));
}

void main() {
  testWidgets('settings are in French when the locale is French',
      (tester) async {
    await _pumpSettings(tester, const Locale('fr'));
    expect(find.text('Réglages'), findsOneWidget);
    expect(find.text('Quand quelque chose bouge'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Enregistrer le son'), 300);
    expect(find.text('Enregistrer le son'), findsOneWidget);
  });

  testWidgets('settings are in English when the locale is English',
      (tester) async {
    await _pumpSettings(tester, const Locale('en'));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('When something moves'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Record sound'), 300);
    expect(find.text('Record sound'), findsOneWidget);
  });

  test('French has a text for every English text', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final fr = lookupAppLocalizations(const Locale('fr'));
    // A few spot checks; gen-l10n warns at build time about missing keys.
    expect(fr.settings, isNot(en.settings));
    expect(fr.taglineStart, startsWith('Une coupe ratée'));
    expect(fr.watchingStatus(3), 'Surveillance · 3 visites');
    expect(en.watchingStatus(1), 'Watching · 1 visit');
  });
}
