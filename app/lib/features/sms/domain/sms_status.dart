/// What the Text messages page needs to know about a person's phone.
class SmsStatus {
  const SmsStatus({
    required this.available,
    required this.canSend,
    required this.verified,
    this.phoneHint,
    this.dailySummary = false,
    this.waterReminder = false,
    this.codePending = false,
  });

  /// Whether phone verification works here.
  final bool available;

  /// Whether messages can be sent here. Verifying works without it.
  final bool canSend;

  /// Whether a phone number is verified for this account.
  final bool verified;

  /// The last digits of the verified number, so the person knows which phone.
  final String? phoneHint;

  /// The two opt-ins, switched separately.
  final bool dailySummary, waterReminder;

  /// Whether a code was sent and is still waiting to be entered.
  final bool codePending;

  /// Status for a build with no messaging, such as the demo.
  static const unavailable = SmsStatus(
    available: false,
    canSend: false,
    verified: false,
  );
}

abstract interface class SmsRepository {
  /// The current phone and opt-in state.
  Future<SmsStatus> status();

  /// Sends a verification code to [phone] once the person has agreed.
  Future<void> requestCode(String phone);

  /// Checks [code]. The phone is verified when it is right.
  Future<SmsStatus> verifyCode(String code);

  /// Switches the daily summary or the water reminder. Null leaves one as it is.
  Future<SmsStatus> setOptIns({bool? dailySummary, bool? waterReminder});

  /// Forgets the phone and every opt-in.
  Future<SmsStatus> removePhone();
}
