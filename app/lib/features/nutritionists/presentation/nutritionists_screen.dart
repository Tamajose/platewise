import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/nutritionist_providers.dart';
import '../domain/nutritionist.dart';

/// A preview of the nutritionist directory. It is not live yet, so a banner
/// says so and the listings are samples.
class NutritionistsScreen extends ConsumerWidget {
  const NutritionistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(nutritionistsProvider);
    return PageScroll(
      children: [
        PageHeading(
          context.tr('Find a nutritionist'),
          detail: context.tr(
            'Names, hospitals, addresses and contact details in one place.',
          ),
        ),
        const SizedBox(height: 16),
        const _ComingSoon(),
        const SizedBox(height: 20),
        SectionTitle(context.tr('Sample listings')),
        const SizedBox(height: 4),
        for (final (index, person) in people.indexed) ...[
          if (index != 0) const Divider(height: 32),
          _Listing(person),
        ],
      ],
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon();

  @override
  Widget build(BuildContext context) => Surface(
    color: context.palette.sage,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.schedule_rounded, color: context.palette.forest),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Coming soon'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'We are building a list of nutritionists you can contact. The people below are samples that show how it will look.',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Listing extends StatelessWidget {
  const _Listing(this.person);
  final Nutritionist person;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodyMedium?.copyWith(color: context.palette.muted);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(
          Icons.person_outline_rounded,
          color: context.palette.card,
          ink: context.palette.muted,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(person.name, style: theme.titleMedium),
              const SizedBox(height: 2),
              Text(person.hospital, style: muted),
              const SizedBox(height: 10),
              _Detail(Icons.place_outlined, person.address),
              const SizedBox(height: 6),
              _Detail(Icons.call_outlined, person.phone),
              const SizedBox(height: 6),
              _Detail(Icons.mail_outline_rounded, person.email),
            ],
          ),
        ),
      ],
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: context.palette.muted),
      const SizedBox(width: 8),
      Expanded(child: SelectableText(text)),
    ],
  );
}
