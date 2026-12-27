import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry/sentry.dart';

/// Báo lỗi về Sentry nếu build với `--dart-define=SENTRY_DSN=...`.
///
/// Dùng gói `sentry` thay cho `sentry_flutter`: phần Android của gói đó gửi dữ
/// liệu không đi qua [scrubEvent], và tắt nó đi thì không báo cáo nào được gửi.
Future<void> startErrorReporting() async {
  const dsn = String.fromEnvironment('SENTRY_DSN');
  if (dsn.isEmpty) return;
  await Sentry.init(
    (options) => options
      ..dsn = dsn
      ..environment = kReleaseMode ? 'production' : 'development'
      ..maxBreadcrumbs = 0
      ..beforeSend = scrubEvent,
  );
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(
      Sentry.captureException(details.exception, stackTrace: details.stack),
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(Sentry.captureException(error, stackTrace: stack));
    // Vẫn in lỗi ra nhật ký như bình thường.
    return false;
  };
}

/// Giữ loại lỗi, vị trí trong mã và hệ điều hành. Thông điệp lỗi có thể chứa
/// số tiền, ghi chú hay email nên không được gửi.
SentryEvent scrubEvent(SentryEvent event, Hint hint) => SentryEvent(
  eventId: event.eventId,
  timestamp: event.timestamp,
  platform: event.platform,
  level: event.level,
  release: event.release,
  environment: event.environment,
  sdk: event.sdk,
  contexts: Contexts(
    operatingSystem: SentryOperatingSystem(
      name: event.contexts.operatingSystem?.name,
      version: event.contexts.operatingSystem?.version,
    ),
  ),
  exceptions: [
    for (final item in event.exceptions ?? const <SentryException>[])
      SentryException(
        type: item.type,
        value: null,
        stackTrace: item.stackTrace,
      ),
  ],
);
