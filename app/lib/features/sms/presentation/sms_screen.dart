import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/sms_status.dart';
import 'sms_controller.dart';

/// Verify a phone number, then choose which text messages to get: a daily
/// calorie summary and a water reminder, each switched on separately.
class SmsScreen extends ConsumerWidget {
  const SmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Standalone(
    title: context.tr('Text messages'),
    body: ref
        .watch(smsControllerProvider)
        .whenAnimated(
          loading: () =>
              PageScroll(children: [LoadingState(context.tr('Loading…'))]),
          error: (e, _) => PageScroll(
            children: [
              ErrorState(
                failureMessage(e),
                retry: () => ref.invalidate(smsControllerProvider),
              ),
            ],
          ),
          data: (status) => PageScroll(
            children: [
              PageHeading(
                context.tr('Text messages'),
                detail: context.tr(
                  'Get a daily calorie summary or a water reminder by text message.',
                ),
              ),
              const SizedBox(height: 18),
              if (!status.available)
                Surface(
                  child: Text(
                    context.tr(
                      'Text messages are not available in this version of the app.',
                    ),
                  ),
                )
              else if (!status.verified)
                _VerifyCard(status)
              else
                _OptIns(status),
              const SizedBox(height: 18),
              DisclaimerNotice(
                text: context.tr(
                  'Calories are estimates. Messages show your meals and totals in plain text, so turn them off if others can see your phone.',
                ),
              ),
            ],
          ),
        ),
  );
}

class _VerifyCard extends ConsumerStatefulWidget {
  const _VerifyCard(this.status);
  final SmsStatus status;

  @override
  ConsumerState<_VerifyCard> createState() => _VerifyCardState();
}

class _VerifyCardState extends ConsumerState<_VerifyCard> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  late bool _sent = widget.status.codePending;
  bool _agreed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work, {bool sends = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
      if (mounted && sends) setState(() => _sent = true);
    } on Object catch (e) {
      if (mounted) setState(() => _error = failureMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(smsControllerProvider.notifier);
    final canSend = _agreed && _phone.text.trim().length >= 6 && !_busy;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(context.tr('Verify your phone number')),
          const SizedBox(height: 10),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            enabled: !_busy,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: context.tr('Your phone number'),
              helperText: context.tr('Banglalink number, such as 01912345678'),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              'PlateWise will text this number only the messages you switch on next. They show your meals, calories and water totals in plain text. Standard message rates may apply. Reply STOP to a message to opt out.',
            ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.palette.muted),
          ),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: _agreed,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(context.tr('I agree to receive these messages')),
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _agreed = value ?? false),
            ),
          ),
          PrimaryButton(
            context.tr(_sent ? 'Send a new code' : 'Send code'),
            icon: Icons.sms_outlined,
            busy: _busy && !_sent,
            onPressed: canSend
                ? () => _run(
                    () => controller.requestCode(_phone.text.trim()),
                    sends: true,
                  )
                : null,
          ),
          if (_sent) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                context.tr('A code was sent. It works for 5 minutes.'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8),
              ],
              enabled: !_busy,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.tr('Verification code'),
              ),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              context.tr('Verify'),
              icon: Icons.check_rounded,
              busy: _busy,
              onPressed: _code.text.length >= 4 && !_busy
                  ? () => _run(() => controller.verifyCode(_code.text))
                  : null,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            ErrorState(_error!),
          ],
        ],
      ),
    );
  }
}

class _OptIns extends ConsumerStatefulWidget {
  const _OptIns(this.status);
  final SmsStatus status;

  @override
  ConsumerState<_OptIns> createState() => _OptInsState();
}

class _OptInsState extends ConsumerState<_OptIns> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on Object catch (e) {
      if (mounted) setState(() => _error = failureMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final yes = await ConfirmationSheet.ask(
      context,
      title: context.tr('Remove this phone number?'),
      message: context.tr(
        'PlateWise will stop sending texts and forget the number.',
      ),
      action: context.tr('Remove'),
      danger: true,
    );
    if (!yes || !mounted) return;
    await _run(ref.read(smsControllerProvider.notifier).removePhone);
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final controller = ref.read(smsControllerProvider.notifier);
    final hint = status.phoneHint;
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            hint == null
                ? context.tr('Phone number verified')
                : context.tr('Verified number ending {p0}', {
                    'p0': context.digits(hint),
                  }),
          ),
          if (!status.canSend) ...[
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Sending is not set up on this server yet, so messages cannot be switched on.',
              ),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.palette.muted),
            ),
          ],
          const SizedBox(height: 6),
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                SwitchListTile(
                  value: status.dailySummary,
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('Daily calorie summary')),
                  subtitle: Text(
                    context.tr(
                      'Your meals and total calories, sent around 11:30 PM.',
                    ),
                  ),
                  onChanged: _busy || (!status.canSend && !status.dailySummary)
                      ? null
                      : (on) =>
                            _run(() => controller.setOptIns(dailySummary: on)),
                ),
                SwitchListTile(
                  value: status.waterReminder,
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('Water reminder')),
                  subtitle: Text(
                    context.tr(
                      'A reminder around 6:30 PM if you have logged less than half your water goal.',
                    ),
                  ),
                  onChanged: _busy || (!status.canSend && !status.waterReminder)
                      ? null
                      : (on) =>
                            _run(() => controller.setOptIns(waterReminder: on)),
                ),
                SwitchListTile(
                  value: status.mealLog,
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('Log meals by text')),
                  subtitle: Text(
                    context.tr(
                      'Text PLATEWISE and what you ate to 21213 to get a calorie estimate, then reply PLATEWISE YES to save it. Up to 5 meals a day.',
                    ),
                  ),
                  onChanged: _busy || (!status.canSend && !status.mealLog)
                      ? null
                      : (on) => _run(() => controller.setOptIns(mealLog: on)),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            ErrorState(_error!),
          ],
          const SizedBox(height: 8),
          SecondaryButton(
            context.tr('Remove phone number'),
            icon: Icons.phone_disabled_outlined,
            onPressed: _busy ? null : _remove,
          ),
        ],
      ),
    );
  }
}
