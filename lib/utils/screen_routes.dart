/// The page for each registration step, as the server names them
const _routes = {
  'personaldetails': '/personal-details',
  'careerdetails': '/career-details',
  'socialdetails': '/social-details',
  'srcmdetails': '/srcm-details',
  'familydetails': '/family-details',
  'partnerpreferences': '/partner-preference',
  'aboutyou': '/about-you',
  'underverification': '/verification-pending',
  'dashboard': '/',
};

/// Where a signed-in member continues. Only a verified member ("dashboard") reaches the home page.
String routeForScreen(String? screenName) =>
    _routes[(screenName ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), '')] ??
    '/personal-details';
