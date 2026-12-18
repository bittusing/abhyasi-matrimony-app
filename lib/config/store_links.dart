/// Where the app is installed from. The one place to change these links.
/// The server (Admin → Settings → App version) can override them; when it sends none, these are used.
class StoreLinks {
  // TODO(release): switch to com.heartfulness.matrimony once its signing files are verified.
  static const playStore = 'https://play.google.com/store/apps/details?id=digi.coder.connectingheart';

  /// Empty until the iOS app is in the App Store.
  static const appStore = '';
}
