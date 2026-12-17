/// The same rule as on the server. Returns what is wrong, or null when the password is fine.
String? checkPassword(String password) {
  if (password.length < 8) return 'Password must be at least 8 characters';
  if (!password.contains(RegExp(r'[A-Za-z]')) ||
      !password.contains(RegExp(r'\d'))) {
    return 'Password must have at least one letter and one number';
  }
  return null;
}
