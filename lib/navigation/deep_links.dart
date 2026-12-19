/// Links to the website (in our emails, in push notifications and on the site itself) open the same page in
/// the app. Android hands https://abhyasimatrimony.com/... links to the app (see AndroidManifest.xml), and the
/// router gets the path. Paths the app shares with the website (/profile/:id, /my-profile, /notifications,
/// /membership) need nothing; the others are translated here.
class DeepLinks {
  DeepLinks._();

  /// A page somebody opened before the app knew who is signed in, or while signed out. The splash and the
  /// login page open it instead of the home page (see [landing]).
  static Uri? _pending;

  /// Pages that are part of signing in or registering: never a target to come back to. (Remembering
  /// "/verification-pending" sent verified members back to that page after logging in.)
  static const _entryPages = {
    '/',
    '/splash',
    '/welcome',
    '/login',
    '/register',
    '/forgot-password',
    '/verification-pending',
    '/personal-details',
    '/career-details',
    '/social-details',
    '/srcm-details',
    '/family-details',
    '/partner-preference',
    '/about-you',
  };

  /// Set at logout: the page being left is not a link to come back to.
  static DateTime? _quietUntil;

  /// Remembers [uri] to open after signing in.
  static void remember(Uri uri) {
    if (_entryPages.contains(uri.path)) return;
    if (_quietUntil != null && DateTime.now().isBefore(_quietUntil!)) return;
    _pending = uri;
  }

  /// Called on logout: forgets any remembered page and ignores the page being left.
  static void forgetOnLogout() {
    _pending = null;
    _quietUntil = DateTime.now().add(const Duration(seconds: 2));
  }

  /// Where a member goes after the splash or the login page: the remembered page instead of the home page.
  /// (Members still registering continue with registration; the page waits.)
  static String landing(String route) => route == '/' && _pending != null ? takePending()! : route;

  /// The remembered page as an app location, and forgets it.
  static String? takePending() {
    final uri = _pending;
    _pending = null;
    if (uri == null) return null;
    return toApp(uri) ?? uri.toString();
  }

  /// The app location for a website path, or null when the app has the same path (or does not know it).
  static String? toApp(Uri uri) {
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    final sub = parts.length > 1 ? parts[1] : null;
    switch (parts.first) {
      case 'activity':
        return _activity(sub);
      case 'matches':
        return switch (sub) {
          'daily' => '/daily-recommendations',
          'new' => '/just-joined',
          _ => '/?tab=0',
        };
      case 'messages':
        return sub == null ? '/?tab=2' : '/chat/${Uri.encodeComponent(sub)}';
      case 'settings':
        return switch (sub) {
          'privacy' => '/privacy-settings',
          'password' => '/change-password',
          'delete' => '/hide-delete-profile',
          'help' => '/help',
          'feedback' => '/feedback',
          'terms' => '/terms',
          _ => '/account-settings',
        };
      case 'delete-account':
        return '/hide-delete-profile';
    }
    return null;
  }

  static String _inbox(String title, List<String> lists, [int tab = 0]) =>
      '/inbox?title=${Uri.encodeComponent(title)}&lists=${lists.join(',')}&tab=$tab';

  static String _activity(String? page) {
    const interests = ['received', 'accepted', 'sent'];
    return switch (page) {
      'received' => _inbox('Interests', interests, 0),
      'accepted' => _inbox('Interests', interests, 1),
      'sent' => _inbox('Interests', interests, 2),
      'visitors' => _inbox('Profile Visits', ['visitors']),
      'shortlisted' => _inbox('Shortlisted Profiles', ['shortlisted']),
      'declined' => _inbox('Declined', ['iDeclined', 'theyDeclined'], 0),
      'declined-me' => _inbox('Declined', ['iDeclined', 'theyDeclined'], 1),
      'contacts' => _inbox('Contacts', ['contactsViewed', 'sharedWithMe', 'sharedByMe']),
      'ignored' => _inbox('Ignored & Blocked', ['ignored', 'blocked'], 0),
      'blocked' => _inbox('Ignored & Blocked', ['ignored', 'blocked'], 1),
      _ => '/?tab=1',
    };
  }
}
