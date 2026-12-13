import '../../../core/data/api/api_client.dart';
import '../../../core/data/json.dart';
import '../domain/sms_status.dart';

SmsStatus _status(Json data) => SmsStatus(
  available: data['available'] == true,
  canSend: data['can_send'] == true,
  verified: data['verified'] == true,
  phoneHint: data['phone_hint'] as String?,
  dailySummary: data['daily_summary'] == true,
  waterReminder: data['water_reminder'] == true,
  mealLog: data['meal_log'] == true,
  codePending: data['code_pending'] == true,
);

class LiveSmsRepository implements SmsRepository {
  const LiveSmsRepository(this._api);
  final ApiClient _api;

  @override
  Future<SmsStatus> status() async => _status(await _api.call('sms_status'));

  @override
  Future<void> requestCode(String phone) async {
    await _api.call('phone_request_code', {'phone': phone, 'consent': true});
  }

  @override
  Future<SmsStatus> verifyCode(String code) async =>
      _status(await _api.call('phone_verify_code', {'code': code}));

  @override
  Future<SmsStatus> setOptIns({
    bool? dailySummary,
    bool? waterReminder,
    bool? mealLog,
  }) async => _status(
    await _api.call('sms_settings', {
      'daily_summary': ?dailySummary,
      'water_reminder': ?waterReminder,
      'meal_log': ?mealLog,
    }),
  );

  @override
  Future<SmsStatus> removePhone() async =>
      _status(await _api.call('phone_remove'));
}

/// The demo has no messaging: sample data never leaves the device.
class DemoSmsRepository implements SmsRepository {
  const DemoSmsRepository();

  @override
  Future<SmsStatus> status() async => SmsStatus.unavailable;

  @override
  Future<void> requestCode(String phone) async {}

  @override
  Future<SmsStatus> verifyCode(String code) async => SmsStatus.unavailable;

  @override
  Future<SmsStatus> setOptIns({
    bool? dailySummary,
    bool? waterReminder,
    bool? mealLog,
  }) async => SmsStatus.unavailable;

  @override
  Future<SmsStatus> removePhone() async => SmsStatus.unavailable;
}
