import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/failure_message.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/widgets/widgets.dart';
import 'profile_details.dart';
import 'profile_form.dart';

/// Account details, body measures and daily targets. They show as plain text;
/// the form with its save button only appears after Edit. The account card
/// belongs to another feature, so the app passes it in as [account].
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.account});

  final Widget Function()? account;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool editing = false;

  void setEditing(bool on) => setState(() => editing = on);

  @override
  Widget build(BuildContext context) => Standalone(
    title: context.tr('Profile and goals'),
    body: ref
        .watch(overviewProvider)
        .whenAnimated(
          loading: () => PageScroll(
            children: [LoadingState(context.tr('Loading your profile…'))],
          ),
          error: (e, _) => PageScroll(
            children: [
              ErrorState(
                failureMessage(e),
                retry: () => ref.invalidate(overviewProvider),
              ),
            ],
          ),
          data: (overview) {
            final profile = overview.profile;
            if (editing || profile == null) {
              return ProfileForm(
                initial: profile,
                onSaved: () => setEditing(false),
                footer: profile == null
                    ? null
                    : [
                        SecondaryButton(
                          context.tr('Cancel'),
                          onPressed: () => setEditing(false),
                        ),
                      ],
              );
            }
            return PageScroll(
              children: [
                if (widget.account != null) ...[
                  widget.account!(),
                  const SizedBox(height: 26),
                ],
                PageHeading(context.tr('Your profile')),
                const SizedBox(height: 14),
                ProfileDetails(profile),
                const SizedBox(height: 16),
                PrimaryButton(
                  context.tr('Edit profile'),
                  icon: Icons.edit_outlined,
                  onPressed: () => setEditing(true),
                ),
              ],
            );
          },
        ),
  );
}
