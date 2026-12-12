import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/sms_status.dart';

/// Overridden by the composition root with the demo or live implementation.
final smsRepositoryProvider = Provider<SmsRepository>(
  (ref) => throw StateError('SMS repository initialization required'),
);
