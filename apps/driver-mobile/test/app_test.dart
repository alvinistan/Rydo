import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_core/mobile_core.dart';
import 'package:driver_mobile/main.dart';

void main() {
  test('uses its own name and welcome text in every language', () {
    for (final locale in Texts.supportedLocales) {
      final texts = lookupTexts(locale);
      expect(app.name(texts), texts.appDriver);
      expect(app.welcome(texts), texts.driverWelcome);
    }
  });

  test('a notification opens its screen, and nothing for what is only on the company website', () {
    String? opens(NotificationLink link) => app.alerts!.open(
      Notification(audience: NotificationAudience.driver, code: 'X', createdAt: DateTime.now(), id: 'n1', link: link, linkId: 'x1', read: false, text: '', title: ''),
    );
    expect(opens(NotificationLink.driverTrip), '/trips/x1');
    expect(opens(NotificationLink.driverPapers), '/papers');
    expect(opens(NotificationLink.earnings), '/earnings');
    expect(opens(NotificationLink.hireLeads), '/company/requests/x1');
    expect(opens(NotificationLink.vehicle), '/company/vans/x1');
    expect(opens(NotificationLink.trip), isNull);
  });
}
