import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:passenger_mobile/main.dart';

void main() {
  test('uses its own name and welcome text in every language', () {
    for (final locale in Texts.supportedLocales) {
      final texts = lookupTexts(locale);
      expect(app.name(texts), texts.appPassenger);
      expect(app.welcome(texts), texts.passengerWelcome);
    }
  });
}
