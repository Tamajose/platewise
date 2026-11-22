import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';

class WaterQuickAdd extends ConsumerStatefulWidget {
  const WaterQuickAdd(this.day, this.goal, {super.key, this.compact = false});
  final DayLog day;
  final int goal;
  final bool compact;
  @override
  ConsumerState<WaterQuickAdd> createState() => _WaterQuickAddState();
}

class _WaterQuickAddState extends ConsumerState<WaterQuickAdd> {
  bool busy = false;
  String? error, pendingId;
  int? pendingAmount;
  Future<void> add(int amount) async {
    if (busy) return;
    if (pendingAmount != amount) pendingId = null;
    final id = pendingId ??= ids.v4();
    pendingAmount = amount;
    setState(() {
      busy = true;
      error = null;
    });
    final repo = ref.read(repositoryProvider);
    final container = ProviderScope.containerOf(context);
    try {
      await repo.saveWater(id, amount);
      pendingId = null;
      if (!mounted) return;
      ref.invalidate(overviewProvider);
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Added $amount ml'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: PlateColors.lime,
            onPressed: () async {
              try {
                await repo.removeWater(id);
              } on Object catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text(visibleError(e))),
                );
              } finally {
                container.invalidate(overviewProvider);
              }
            },
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.day.waterMl;
    return Surface(
      color: PlateColors.water,
      border: const Color(0xFFD4E7E9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const IconTile(
                Icons.water_drop_outlined,
                color: Colors.white,
                ink: PlateColors.blue,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hydration',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: PlateColors.blue),
                    ),
                    Text(
                      '${number(amount)} / ${number(widget.goal)} ml',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(color: PlateColors.blue),
                    ),
                  ],
                ),
              ),
              if (widget.compact)
                IconButton(
                  onPressed: () => context.push('/water'),
                  tooltip: 'Open water log',
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    color: PlateColors.blue,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (amount / widget.goal).clamp(0, 1).toDouble(),
              minHeight: 7,
              semanticsLabel: '$amount of ${widget.goal} milliliters logged',
              color: PlateColors.blue,
              backgroundColor: const Color(0xFFCADFE5),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 5,
            children: [
              for (final preset in [250, 500])
                SecondaryButton(
                  '+$preset ml',
                  onPressed: busy ? null : () => add(preset),
                ),
              if (!widget.compact)
                SecondaryButton(
                  'Custom',
                  icon: Icons.add,
                  onPressed: busy
                      ? null
                      : () async {
                          final value = await waterAmount(context);
                          if (value != null && mounted) await add(value);
                        },
                ),
            ],
          ),
          if (busy) const LoadingState('Saving water…'),
          if (error != null) ...[
            const SizedBox(height: 8),
            ErrorState(
              error!,
              retry: pendingAmount == null ? null : () => add(pendingAmount!),
            ),
          ],
        ],
      ),
    );
  }
}

class WaterScreen extends ConsumerWidget {
  const WaterScreen({super.key});
  Future<void> update(
    BuildContext context,
    WidgetRef ref,
    WaterEntry entry, {
    required bool delete,
  }) async {
    final repo = ref.read(repositoryProvider);
    try {
      if (delete) {
        final yes = await ConfirmationSheet.ask(
          context,
          title: 'Remove water entry?',
          message: 'Your hydration total will update.',
          action: 'Remove entry',
          danger: true,
        );
        if (!yes || !context.mounted) return;
        await repo.removeWater(entry.id);
      } else {
        final next = await waterAmount(context, initial: entry.amount);
        if (next == null || !context.mounted) return;
        await repo.saveWater(entry.id, next, revision: entry.revision);
      }
    } on Object catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(visibleError(e))));
      }
    } finally {
      if (context.mounted) ref.invalidate(overviewProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Standalone(
    title: 'Water',
    body: ref
        .watch(overviewProvider)
        .when(
          loading: () => const PageScroll(
            children: [LoadingState('Loading your water log…')],
          ),
          error: (e, _) => PageScroll(
            children: [
              ErrorState(
                visibleError(e),
                retry: () => ref.invalidate(overviewProvider),
              ),
            ],
          ),
          data: (overview) => PageScroll(
            children: [
              const PageHeading(
                'Water log',
                detail: 'Review what you’ve recorded today.',
              ),
              const SizedBox(height: 12),
              WaterQuickAdd(
                overview.today,
                overview.profile?.waterGoal ?? 2000,
              ),
              const SizedBox(height: 12),
              SecondaryButton(
                'Edit daily water goal',
                onPressed: () => context.push('/profile'),
              ),
              const SizedBox(height: 15),
              const SectionTitle('Entries today'),
              const SizedBox(height: 8),
              if (overview.today.water.isEmpty)
                const EmptyState(
                  'No water logged yet',
                  'Use a preset or add a custom amount.',
                  icon: Icons.water_drop_outlined,
                ),
              for (final entry in overview.today.water.reversed) ...[
                Surface(
                  padding: const EdgeInsets.fromLTRB(11, 1, 3, 1),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const IconTile(
                      Icons.water_drop_outlined,
                      color: PlateColors.water,
                      ink: PlateColors.blue,
                    ),
                    title: Text('${number(entry.amount)} ml'),
                    subtitle: Text(
                      DateFormat.jm().format(
                        localTime(entry.at, overview.zone),
                      ),
                    ),
                    trailing: PopupMenuButton<bool>(
                      tooltip: 'Water entry actions',
                      onSelected: (delete) =>
                          update(context, ref, entry, delete: delete),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: false, child: Text('Edit amount')),
                        PopupMenuItem(value: true, child: Text('Remove entry')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
              ],
            ],
          ),
        ),
  );
}

Future<int?> waterAmount(BuildContext context, {int? initial}) =>
    showDialog<int>(
      context: context,
      builder: (_) => _WaterAmountDialog(initial),
    );

class _WaterAmountDialog extends StatefulWidget {
  const _WaterAmountDialog(this.initial);
  final int? initial;
  @override
  State<_WaterAmountDialog> createState() => _WaterAmountDialogState();
}

class _WaterAmountDialogState extends State<_WaterAmountDialog> {
  final form = GlobalKey<FormState>();
  late final TextEditingController controller;
  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initial?.toString());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void submit() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, int.parse(controller.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Add water' : 'Edit water'),
    scrollable: true,
    content: Form(
      key: form,
      child: TextFormField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        onFieldSubmitted: (_) => submit(),
        decoration: const InputDecoration(labelText: 'Amount (ml)'),
        validator: (value) {
          final n = int.tryParse(value!.trim());
          return n == null || n < 1 || n > 2000 ? 'Enter 1–2,000 ml.' : null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      PrimaryButton('Save water', onPressed: submit),
    ],
  );
}
