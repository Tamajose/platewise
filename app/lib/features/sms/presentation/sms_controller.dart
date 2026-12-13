import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sms_providers.dart';
import '../domain/sms_status.dart';

/// The person's phone and opt-ins. Each change returns the new state, which
/// replaces the old one, so the page always shows what the server holds.
class SmsController extends AsyncNotifier<SmsStatus> {
  @override
  Future<SmsStatus> build() => ref.watch(smsRepositoryProvider).status();

  SmsRepository get _repository => ref.read(smsRepositoryProvider);

  Future<void> requestCode(String phone) async {
    await _repository.requestCode(phone);
    final current = state.value;
    if (ref.mounted && current != null) {
      state = AsyncData(
        SmsStatus(
          available: current.available,
          canSend: current.canSend,
          verified: false,
          codePending: true,
        ),
      );
    }
  }

  Future<void> verifyCode(String code) async {
    final next = await _repository.verifyCode(code);
    if (ref.mounted) state = AsyncData(next);
  }

  Future<void> setOptIns({
    bool? dailySummary,
    bool? waterReminder,
    bool? mealLog,
  }) async {
    final next = await _repository.setOptIns(
      dailySummary: dailySummary,
      waterReminder: waterReminder,
      mealLog: mealLog,
    );
    if (ref.mounted) state = AsyncData(next);
  }

  Future<void> removePhone() async {
    final next = await _repository.removePhone();
    if (ref.mounted) state = AsyncData(next);
  }
}

final smsControllerProvider =
    AsyncNotifierProvider.autoDispose<SmsController, SmsStatus>(
      SmsController.new,
    );
