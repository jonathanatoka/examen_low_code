import 'package:flutter_test/flutter_test.dart';
import 'package:vulnscan_desktop/core/theme/app_theme.dart';

void main() {
  test('theme exposes Material 3', () {
    expect(AppTheme.light.useMaterial3, isTrue);
  });
}
