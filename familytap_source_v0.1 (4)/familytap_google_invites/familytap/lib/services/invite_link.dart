/// Parses FamilyTap invitation links from the HTTPS domain and legacy scheme.
String? inviteCodeFromUri(Uri uri) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final isHttps = uri.scheme == 'https' &&
      (uri.host == 'familytap-75685.web.app' || uri.host == 'familytap-75685.firebaseapp.com') &&
      uri.pathSegments.length == 2 && uri.pathSegments.first == 'join';
  final isLegacy = uri.scheme == 'familytap' && uri.host == 'join' && uri.pathSegments.length == 1;
  if (!isHttps && !isLegacy) return null;
  final code = (isHttps ? uri.pathSegments[1] : uri.pathSegments.single).toUpperCase();
  if (code.length != 10 || code.split('').any((character) => !alphabet.contains(character))) return null;
  return code;
}
