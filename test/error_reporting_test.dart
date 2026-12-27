import 'dart:convert';

import 'package:flutter_qlct/app/error_reporting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry/sentry.dart';

void main() {
  test('reports keep the error type and drop everything the user typed', () {
    final event = SentryEvent(
      message: SentryMessage('bi-mat-1'),
      user: SentryUser(email: 'bi-mat-2@example.com'),
      breadcrumbs: [Breadcrumb(message: 'bi-mat-3')],
      tags: {'note': 'bi-mat-4'},
      exceptions: [SentryException(type: 'FormatException', value: 'bi-mat-5')],
      release: '1.0.0',
    );
    final sent = jsonEncode(scrubEvent(event, Hint()).toJson());
    expect(sent, contains('FormatException'));
    expect(sent, contains('1.0.0'));
    expect(sent, isNot(contains('bi-mat')));
  });
}
