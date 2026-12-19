import 'package:abhyasi_matrimony/navigation/deep_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? app(String path) => DeepLinks.toApp(Uri.parse('https://abhyasimatrimony.com$path'));

  test('website paths from emails and pushes open the matching app page', () {
    expect(app('/activity/received'), '/inbox?title=Interests&lists=received,accepted,sent&tab=0');
    expect(app('/activity/declined-me'), '/inbox?title=Declined&lists=iDeclined,theyDeclined&tab=1');
    expect(app('/activity/visitors'), '/inbox?title=Profile%20Visits&lists=visitors&tab=0');
    expect(app('/activity'), '/?tab=1');
    expect(app('/matches/daily'), '/daily-recommendations');
    expect(app('/matches'), '/?tab=0');
    expect(app('/messages/abc123'), '/chat/abc123');
    expect(app('/messages'), '/?tab=2');
    expect(app('/settings'), '/account-settings');
    expect(app('/settings/privacy'), '/privacy-settings');
    expect(app('/delete-account'), '/hide-delete-profile');
  });

  test('paths the app shares with the website are left alone', () {
    expect(app('/profile/abc123'), isNull);
    expect(app('/my-profile'), isNull);
    expect(app('/'), isNull);
  });

  test('a page opened while signed out opens after login, once', () {
    DeepLinks.remember(Uri.parse('/activity/visitors'));
    expect(DeepLinks.landing('/personal-details'), '/personal-details', reason: 'registration comes first');
    expect(DeepLinks.landing('/'), '/inbox?title=Profile%20Visits&lists=visitors&tab=0');
    expect(DeepLinks.landing('/'), '/');
    DeepLinks.remember(Uri.parse('/login'));
    expect(DeepLinks.landing('/'), '/', reason: 'sign-in pages are not remembered');
  });

  test('the verification page and registration steps are never reopened after login', () {
    DeepLinks.remember(Uri.parse('/verification-pending'));
    DeepLinks.remember(Uri.parse('/about-you'));
    expect(DeepLinks.landing('/'), '/', reason: 'a verified member logging in goes home');
  });

  test('the page left at logout does not reopen at the next login', () {
    DeepLinks.forgetOnLogout();
    DeepLinks.remember(Uri.parse('/settings'));
    expect(DeepLinks.landing('/'), '/');
  });
}
