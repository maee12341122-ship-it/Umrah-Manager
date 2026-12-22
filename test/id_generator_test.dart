import 'package:flutter_test/flutter_test.dart';
import 'package:umrah_manager/utils/id_generator.dart';

void main() {
  test('newUuid returns a unique RFC 4122 version 4 identifier', () {
    final first = newUuid();
    final second = newUuid();
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    expect(pattern.hasMatch(first), isTrue);
    expect(pattern.hasMatch(second), isTrue);
    expect(first, isNot(second));
  });
}
