import 'package:flutter_test/flutter_test.dart';
import 'package:familytap/services/invite_link.dart';

void main() {
  group('inviteCodeFromUri', () {
    test('accepts a valid FamilyTap invite URI', () {
      expect(inviteCodeFromUri(Uri.parse('familytap://join/ABCD234567')), 'ABCD234567');
    });

    test('accepts the HTTPS Hosting invite URL', () {
      expect(inviteCodeFromUri(Uri.parse('https://familytap-75685.web.app/join/ABCD234567')), 'ABCD234567');
    });

    test('normalizes code to uppercase', () {
      expect(inviteCodeFromUri(Uri.parse('familytap://join/abcd234567')), 'ABCD234567');
    });

    test('rejects a different scheme or host', () {
      expect(inviteCodeFromUri(Uri.parse('https://join/ABCD234567')), isNull);
      expect(inviteCodeFromUri(Uri.parse('familytap://other/ABCD234567')), isNull);
    });

    test('rejects malformed or ambiguous codes', () {
      expect(inviteCodeFromUri(Uri.parse('familytap://join/ABCD23456')), isNull);
      expect(inviteCodeFromUri(Uri.parse('familytap://join/ABCDIO4567')), isNull);
      expect(inviteCodeFromUri(Uri.parse('familytap://join/ABCD234567/EXTRA')), isNull);
    });
  });
}
