import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/domain/domain.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/account_providers.dart';
import '../domain/account_info.dart';
import '../../../core/l10n/l10n.dart';

/// The person's own page: who they are and their body measures and goals.
/// Account, language and privacy live under settings.
class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    return ref
        .watch(overviewProvider)
        .whenAnimated(
          loading: () => PageScroll(
            children: [LoadingState(context.tr('Loading profile…'))],
          ),
          error: (e, _) => PageScroll(
            children: [
              ErrorState(
                failureMessage(e),
                retry: () => ref.invalidate(overviewProvider),
              ),
            ],
          ),
          data: (overview) => demo
              ? _body(context, ref, overview.profile, demo: true)
              : ref
                    .watch(accountProvider)
                    .whenAnimated(
                      loading: () => PageScroll(
                        children: [
                          LoadingState(context.tr('Loading profile…')),
                        ],
                      ),
                      error: (e, _) => _body(
                        context,
                        ref,
                        overview.profile,
                        demo: false,
                        problem: failureMessage(e),
                      ),
                      data: (account) => _body(
                        context,
                        ref,
                        overview.profile,
                        demo: false,
                        account: account,
                      ),
                    ),
        );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    Profile? profile, {
    required bool demo,
    AccountInfo? account,
    String? problem,
  }) {
    final imperial = profile?.units == 'us';
    final identity = demo
        ? 'Demo on this device'
        : account == null
        ? 'Signed in'
        : account.guest
        ? 'Guest'
        : account.email ?? 'Signed in';
    return PageScroll(
      children: [
        PageHeading(context.tr('You')),
        const SizedBox(height: 14),
        _Identity(
          title: identity,
          detail: demo
              ? 'Sample data stays on this device.'
              : account == null
              ? 'Your account details could not be loaded.'
              : account.guest
              ? 'Add an email to keep this log on any device.'
              : 'Signed in',
        ),
        const SizedBox(height: 18),
        if (problem != null) ...[
          ErrorState(problem, retry: () => ref.invalidate(accountProvider)),
          const SizedBox(height: 12),
        ],
        if (profile != null) ...[
          Row(
            children: [
              Expanded(
                child: _Stat(
                  'Daily target',
                  profile.target == null
                      ? 'Not set'
                      : context.tr('{p0} kcal', {
                          'p0': context.number(profile.target!),
                        }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  'Water goal',
                  context.tr('{p0} ml', {
                    'p0': context.number(profile.waterGoal),
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            children: [
              _Row(
                'Height',
                imperial
                    ? context.tr('{p0} in', {
                        'p0': profile.displayHeight.toStringAsFixed(1),
                      })
                    : context.tr('{p0} cm', {
                        'p0': profile.displayHeight.toStringAsFixed(0),
                      }),
              ),
              _Row(
                'Weight',
                imperial
                    ? context.tr('{p0} lb', {
                        'p0': profile.displayWeight.toStringAsFixed(1),
                      })
                    : context.tr('{p0} kg', {
                        'p0': profile.displayWeight.toStringAsFixed(1),
                      }),
              ),
              _Row(
                'BMI',
                context.tr('{p0} · screening only', {
                  'p0': profile.bmi.toStringAsFixed(1),
                }),
              ),
              _Row('Units', imperial ? 'US' : 'Metric'),
              _Row('Time zone', profile.zone, last: true),
            ],
          ),
        ] else
          Surface(
            child: Text(
              context.tr(
                'Your profile is not set up yet. Open the app again to finish setup.',
              ),
            ),
          ),
        const SizedBox(height: 22),
        Surface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                _Link(
                  icon: Icons.insights_outlined,
                  title: context.tr('Progress'),
                  detail: context.tr('Your last seven days'),
                  onTap: () => context.push(Routes.progress),
                ),
                _Link(
                  icon: Icons.medical_services_outlined,
                  title: context.tr('Find a nutritionist'),
                  detail: context.tr('Coming soon'),
                  onTap: () => context.push(Routes.nutritionists),
                ),
                _Link(
                  icon: Icons.water_drop_outlined,
                  title: context.tr('Water log'),
                  detail: context.tr('Entries and daily goal'),
                  onTap: () => context.push(Routes.water),
                ),
                if (profile != null) ...[
                  _Link(
                    icon: Icons.tune_rounded,
                    title: context.tr('Edit profile and goals'),
                    detail: context.tr('Height, weight, units and targets'),
                    onTap: () => context.push(Routes.profile),
                  ),
                  _Link(
                    icon: Icons.calculate_outlined,
                    title: context.tr('Estimate adult energy needs'),
                    detail: context.tr(
                      'A starting point for your daily target',
                    ),
                    onTap: () => context.push(Routes.energy),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Surface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                _Link(
                  icon: Icons.file_download_outlined,
                  title: context.tr('Export stats'),
                  detail: context.tr(
                    'Daily calories and water as a spreadsheet',
                  ),
                  onTap: () => context.push(Routes.export),
                ),
                _Link(
                  icon: Icons.sms_outlined,
                  title: context.tr('Text messages'),
                  detail: context.tr('Daily summary and water reminders'),
                  onTap: () => context.push(Routes.sms),
                ),
                _Link(
                  icon: Icons.shield_outlined,
                  title: context.tr('Settings and privacy'),
                  detail: context.tr('Account, language, data and deletion'),
                  onTap: () => context.push(Routes.settings),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        DisclaimerNotice(
          text: context.tr(
            'BMI is a screening measure. PlateWise does not give medical advice.',
          ),
        ),
      ],
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.title, required this.detail});
  final String title, detail;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: context.palette.card,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.person_rounded,
            color: context.palette.muted,
            size: 32,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  context.tr(title),
                  style: t.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.tr(detail),
                style: t.bodyMedium?.copyWith(color: context.palette.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(label),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 4),
        Text(context.tr(value), style: Theme.of(context).textTheme.titleLarge),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.last = false});
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12, top: 0),
    child: Row(
      children: [
        Expanded(
          child: Text(
            context.tr(label),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.palette.muted),
          ),
        ),
        Flexible(
          child: Text(
            context.tr(value),
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ),
      ],
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: context.palette.forest),
    title: Text(context.tr(title)),
    subtitle: Text(context.tr(detail)),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}
