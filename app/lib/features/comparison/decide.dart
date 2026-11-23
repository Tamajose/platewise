import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import '../meal_logging/capture.dart';
import '../meal_logging/review.dart';
import 'decision_models.dart';

int? suggestedBudget(Overview? overview) {
  final log = overview?.today;
  final target = log?.target;
  if (target == null || log == null) return null;
  final remaining = target - log.representative;
  return remaining > 0 ? remaining : null;
}

class DecideScreen extends ConsumerStatefulWidget {
  const DecideScreen({super.key});
  @override
  ConsumerState<DecideScreen> createState() => _DecideScreenState();
}

class _DecideScreenState extends ConsumerState<DecideScreen> {
  final budget = TextEditingController();
  late final PlateRepository repository;
  final photos = <Uint8List?>[null, null];
  final paths = <String?>[null, null];
  DecisionResult? result;
  String? error;
  bool busy = false, preset = true;
  int? resultBudget;

  @override
  void initState() {
    super.initState();
    repository = ref.read(repositoryProvider);
  }

  @override
  void dispose() {
    for (final path in paths) {
      unawaited(discard(path));
    }
    budget.dispose();
    super.dispose();
  }

  Future<void> discard(String? path) async {
    try {
      await repository.discardPhoto(path);
    } on Object {
      /* Retention sweep can retry. */
    }
  }

  int? readBudget(Overview? overview) {
    if (preset) return suggestedBudget(overview);
    final entered = int.tryParse(budget.text.trim());
    if (budget.text.trim().isNotEmpty &&
        (entered == null || entered < 1 || entered > 5000)) {
      throw const PlateError(
        'Enter a meal budget from 1 to 5,000 kcal, or leave it blank.',
      );
    }
    return entered;
  }

  Future<void> pick(int index) async {
    final source = await choosePhotoSource(context);
    if (source == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final photo = await pickFoodPhoto(source);
      if (photo == null || !mounted) return;
      final previous = paths[index];
      setState(() {
        photos[index] = photo;
        paths[index] = null;
        result = null;
      });
      await discard(previous);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void remove(int index) {
    final previous = paths[index];
    setState(() {
      if (index == 2) {
        paths.removeAt(index);
        photos.removeAt(index);
      } else {
        paths[index] = null;
        photos[index] = null;
      }
      result = null;
    });
    unawaited(discard(previous));
  }

  Future<void> comparePhotos() async {
    final overview = ref.read(overviewProvider).value;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final selectedBudget = readBudget(overview);
      final attempts = await Future.wait([
        for (var i = 0; i < photos.length; i++)
          if (photos[i] != null)
            (() async {
              try {
                final path = paths[i] ?? await repository.upload(photos[i]!);
                if (!mounted) {
                  await discard(path);
                  return (key: '$i', path: null, error: 'Comparison closed.');
                }
                paths[i] = path;
                if (path == null) {
                  return (
                    key: '$i',
                    path: null,
                    error: 'Live photo analysis is unavailable in demo mode.',
                  );
                }
                return (key: '$i', path: path, error: null);
              } on Object catch (e) {
                return (key: '$i', path: null, error: visibleError(e));
              }
            })(),
      ]);
      final ready = attempts
          .where((x) => x.path != null)
          .map((x) => DecisionOption.photo(x.key, x.path))
          .toList();
      final failures = attempts
          .where((x) => x.error != null)
          .map((x) => (key: x.key, message: x.error!, retryable: true))
          .toList();
      final DecisionResult outcome;
      if (ready.length >= 2) {
        final ranked = await repository.compare(ready, selectedBudget);
        outcome = DecisionResult(ranked.meals, [
          ...ranked.failures,
          ...failures,
        ]);
      } else if (ready.length == 1) {
        try {
          final draft = await repository.analyzePhoto(ready.single.path);
          final fit = budgetFit(draft.range, selectedBudget);
          outcome = DecisionResult([
            RankedMeal(ready.single.key, draft, 1, fit, fitReason(fit)),
          ], failures);
        } on Object catch (e) {
          if (mounted) {
            setState(
              () => result = DecisionResult(const [], [
                ...failures,
                (
                  key: ready.single.key,
                  message: visibleError(e),
                  retryable: true,
                ),
              ]),
            );
          }
          return;
        }
      } else {
        outcome = DecisionResult(const [], failures);
      }
      if (mounted) {
        setState(() {
          result = outcome;
          resultBudget = selectedBudget;
        });
      }
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> launchMenu({bool scan = false, bool sample = false}) async {
    String? path;
    final Overview? overview = ref.read(overviewProvider).value;
    final profile = overview?.profile;
    try {
      final selectedBudget = readBudget(overview);
      final List<MenuOption> options;
      Uint8List? bytes;
      if (scan) {
        final source = await choosePhotoSource(context);
        if (!mounted || source == null) return;
        setState(() {
          busy = true;
          error = null;
        });
        bytes = await pickFoodPhoto(source);
        if (bytes == null || !mounted) return;
        path = await repository.upload(bytes);
        options = await repository.extractMenu(path);
      } else {
        options = sample
            ? const [
                MenuOption(
                  'Chicken tikka rice bowl',
                  portion: 'One bowl with rice',
                ),
                MenuOption('Vegetable khichuri', portion: 'One bowl'),
                MenuOption('Chicken biryani', portion: 'One medium portion'),
              ]
            : const [MenuOption(''), MenuOption('')];
      }
      if (mounted) {
        await context.push(
          '/menu-review',
          extra: MenuReviewArgs(
            options,
            selectedBudget,
            photo: bytes,
            sample: sample,
            language: profile?.language ?? 'en',
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      await discard(path);
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose(RankedMeal candidate) async {
    final index = int.tryParse(candidate.key);
    final image = index == null ? null : photos[index];
    final saved = await context.push<bool>(
      '/review',
      extra: ReviewArgs(
        candidate.draft.choose(MealSource.comparison),
        photo: image,
        discardOnLeave: false,
      ),
    );
    if (saved == true && mounted) {
      setState(() => result = null);
      final cleanup = [...paths];
      for (var i = 0; i < paths.length; i++) {
        paths[i] = null;
        photos[i] = null;
      }
      unawaited(Future.wait(cleanup.map(discard)));
      context.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(overviewProvider).value;
    final current = suggestedBudget(overview);
    return PageScroll(
      maxWidth: 1080,
      children: [
        const PageHeading(
          'Decide',
          detail: 'Compare portions and calorie ranges before you choose.',
        ),
        const SizedBox(height: 15),
        Surface(
          color: PlateColors.sage,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(Icons.track_changes_rounded, color: Colors.white),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Meal budget',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      preset
                          ? (current == null
                                ? 'No positive daily budget available'
                                : '${number(current)} kcal remaining today')
                          : 'Set a budget for this meal',
                    ),
                    if (!preset) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: budget,
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Meal budget (kcal)',
                          hintText: 'Optional',
                        ),
                        onChanged: (_) => setState(() => result = null),
                      ),
                    ],
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              preset = !preset;
                              result = null;
                            }),
                      child: Text(
                        preset
                            ? 'Set a meal budget'
                            : 'Use today’s remaining budget',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        AdaptiveColumns(
          primaryFlex: 5,
          secondaryFlex: 6,
          primary: Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                  'Compare from a menu',
                  detail: 'Review dish names and portions before comparing.',
                ),
                const SizedBox(height: 14),
                if (repository.demo) ...[
                  PrimaryButton(
                    'Review sample menu',
                    icon: Icons.restaurant_menu_rounded,
                    onPressed: busy ? null : () => launchMenu(sample: true),
                  ),
                  const SizedBox(height: 8),
                ],
                SecondaryButton(
                  'Choose menu photo',
                  icon: Icons.photo_library_outlined,
                  onPressed: busy ? null : () => launchMenu(scan: true),
                ),
                TextButton(
                  onPressed: busy ? null : launchMenu,
                  child: const Text('Type menu dishes'),
                ),
              ],
            ),
          ),
          secondary: Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionTitle(
                  'Compare meal photos',
                  detail: 'Add two or three options.',
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < photos.length; i++) ...[
                  Surface(
                    color: PlateColors.canvas,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        if (photos[i] != null)
                          SizedBox(
                            width: 54,
                            child: FoodPicture(bytes: photos[i], height: 48),
                          )
                        else
                          const IconTile(Icons.add_a_photo_outlined),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            photos[i] == null
                                ? 'Meal option ${i + 1}'
                                : 'Photo ${i + 1} added',
                          ),
                        ),
                        IconButton(
                          onPressed: busy ? null : () => pick(i),
                          icon: Icon(
                            photos[i] == null ? Icons.add : Icons.edit_outlined,
                          ),
                          tooltip: photos[i] == null
                              ? 'Add photo ${i + 1}'
                              : 'Replace photo ${i + 1}',
                        ),
                        if (photos[i] != null || i == 2)
                          IconButton(
                            onPressed: busy ? null : () => remove(i),
                            icon: const Icon(Icons.close_rounded),
                            tooltip: 'Remove option ${i + 1}',
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (photos.length < 3)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              photos.add(null);
                              paths.add(null);
                            }),
                      icon: const Icon(Icons.add),
                      label: const Text('Add a third option'),
                    ),
                  ),
                PrimaryButton(
                  'Compare photos',
                  icon: Icons.compare_arrows_rounded,
                  busy: busy,
                  onPressed: photos.nonNulls.length >= 2 ? comparePhotos : null,
                ),
              ],
            ),
          ),
        ),
        if (busy) const LoadingState('Working on your options…'),
        if (error != null) ...[const SizedBox(height: 10), ErrorState(error!)],
        if (result != null) ...[
          const SizedBox(height: 16),
          DecisionResults(
            result!,
            budget: resultBudget,
            choose: choose,
            onRetry: busy ? null : comparePhotos,
          ),
        ],
        if (result == null) ...[
          const SizedBox(height: 14),
          const DisclaimerNotice(),
        ],
      ],
    );
  }
}

class BudgetFitBadge extends StatelessWidget {
  const BudgetFitBadge(this.fit, {super.key});
  final BudgetFit fit;
  @override
  Widget build(BuildContext context) => IndicatorTag(
    fit.label,
    icon: fit == BudgetFit.fits
        ? Icons.check_circle_outline
        : Icons.info_outline,
    foreground: fit == BudgetFit.fits || fit == BudgetFit.noBudget
        ? PlateColors.forest
        : PlateColors.amberInk,
    background: fit == BudgetFit.fits || fit == BudgetFit.noBudget
        ? PlateColors.sage
        : PlateColors.amber,
  );
}

class DecisionResults extends StatelessWidget {
  const DecisionResults(
    this.result, {
    super.key,
    required this.budget,
    required this.choose,
    this.onRetry,
  });
  final DecisionResult result;
  final int? budget;
  final void Function(RankedMeal) choose;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        'Comparison results',
        detail: budget == null
            ? 'No meal budget selected'
            : '${number(budget!)} kcal meal budget',
      ),
      const SizedBox(height: 8),
      if (result.meals.length == 1)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'One option was estimated. Review it while you retry the others.',
          ),
        ),
      for (final failure in result.failures) ...[
        ErrorState(
          'Option ${(int.tryParse(failure.key) ?? 0) + 1} · ${failure.message}',
        ),
        const SizedBox(height: 7),
      ],
      if (result.failures.isNotEmpty && onRetry != null)
        SecondaryButton('Retry comparison', onPressed: onRetry),
      LayoutBuilder(
        builder: (context, size) {
          final count = result.meals.length;
          final wide =
              count >= 2 &&
              size.maxWidth >= count * 257 &&
              MediaQuery.textScalerOf(context).scale(14) <= 20;
          final width = wide
              ? (size.maxWidth - (count - 1) * 10) / count
              : size.maxWidth;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final candidate in result.meals)
                SizedBox(
                  width: width,
                  child: RankedMealCard(
                    candidate,
                    best:
                        candidate.rank == 1 &&
                        candidate.fit == BudgetFit.fits &&
                        count >= 2,
                    onChoose: () => choose(candidate),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 10),
      const DisclaimerNotice(),
    ],
  );
}

class RankedMealCard extends StatelessWidget {
  const RankedMealCard(
    this.meal, {
    super.key,
    required this.onChoose,
    this.best = false,
  });
  final RankedMeal meal;
  final VoidCallback onChoose;
  final bool best;
  @override
  Widget build(BuildContext context) {
    final draft = meal.draft;
    final nutrients = nutrientTotals(draft.items);
    final protein = nutrients[Nutrient.protein]!.value;
    return Surface(
      color: best ? PlateColors.sage : PlateColors.surface,
      border: best ? const Color(0xFF9FB88F) : PlateColors.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rank ${meal.rank}${best ? ' · Best fit for your budget' : ''}',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: PlateColors.forest),
          ),
          const SizedBox(height: 4),
          Text(draft.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 7),
          Text(
            '${draft.range.label} kcal',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text(draft.items.map((item) => item.portion).join(' + ')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              BudgetFitBadge(meal.fit),
              ConfidenceBadge(draft.confidence),
            ],
          ),
          const SizedBox(height: 8),
          Text(meal.reason),
          if (draft.assumptions.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              draft.assumptions.first,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 5),
          Text(
            protein != null
                ? 'Estimated protein · ${protein.toStringAsFixed(1)} g (${nutrients[Nutrient.protein]!.known}/${draft.items.length} items)'
                : 'Protein estimate unavailable',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: best
                ? PrimaryButton('Choose this meal', onPressed: onChoose)
                : SecondaryButton('Choose this meal', onPressed: onChoose),
          ),
        ],
      ),
    );
  }
}

class MenuReviewArgs {
  const MenuReviewArgs(
    this.options,
    this.budget, {
    this.photo,
    this.sample = false,
    this.language = 'en',
  });
  final List<MenuOption> options;
  final int? budget;
  final bool sample;
  final Uint8List? photo;
  final String language;
}

class MenuReviewScreen extends ConsumerStatefulWidget {
  const MenuReviewScreen(this.args, {super.key});
  final MenuReviewArgs args;
  @override
  ConsumerState<MenuReviewScreen> createState() => _MenuReviewScreenState();
}

class _MenuReviewScreenState extends ConsumerState<MenuReviewScreen> {
  late List<MenuOption> options;
  late Set<int> selected;
  DecisionResult? result;
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    options = [...widget.args.options];
    selected = {for (var i = 0; i < options.length && i < 3; i++) i};
  }

  Future<void> edit(int index) async {
    final food = options[index];
    final next = await showDialog<MenuOption>(
      context: context,
      builder: (_) => _MenuDishDialog(food),
    );
    if (next != null && mounted) {
      setState(() {
        options[index] = next;
        result = null;
        error = null;
      });
    }
  }

  Future<void> compare() async {
    if (selected.length < 2 ||
        selected.any((i) => options[i].name.trim().isEmpty)) {
      setState(
        () => error = 'Enter names and select two or three dishes to compare.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final ids = selected.toList()..sort();
      final result = await ref.read(repositoryProvider).compare([
        for (final i in ids)
          DecisionOption.menu('$i', options[i], language: widget.args.language),
      ], widget.args.budget);
      if (mounted) setState(() => this.result = result);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose(RankedMeal choice) async {
    final saved = await context.push<bool>(
      '/review',
      extra: ReviewArgs(choice.draft.choose(MealSource.menu)),
    );
    if (saved == true && mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context) => Standalone(
    title: 'Review menu',
    body: PageScroll(
      maxWidth: 880,
      children: [
        PageHeading(
          'Check menu options',
          detail: widget.args.sample
              ? 'Sample menu. Edit any dish, then compare two or three options.'
              : 'Correct names and portions. Leave calories blank when the menu gives only a price.',
        ),
        const SizedBox(height: 12),
        if (widget.args.photo != null) ...[
          FoodPicture(bytes: widget.args.photo),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < options.length; i++) ...[
          Surface(
            padding: const EdgeInsets.fromLTRB(2, 4, 4, 4),
            child: Row(
              children: [
                Checkbox(
                  value: selected.contains(i),
                  semanticLabel: 'Select menu dish ${i + 1}',
                  onChanged: busy
                      ? null
                      : (value) {
                          setState(() {
                            if (value == true && selected.length < 3) {
                              selected.add(i);
                            }
                            if (value == false) selected.remove(i);
                            result = null;
                          });
                        },
                ),
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      options[i].name.isEmpty
                          ? 'Enter dish ${i + 1}'
                          : options[i].name,
                    ),
                    subtitle: Text(
                      '${options[i].portion ?? 'Portion unlisted'} · ${options[i].kcal == null ? 'Inference needed' : '${options[i].kcal} kcal entered'}',
                    ),
                    onTap: busy ? null : () => edit(i),
                  ),
                ),
                IconButton(
                  onPressed: busy ? null : () => edit(i),
                  tooltip: 'Edit dish ${i + 1}',
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (options.length < 18)
          TextButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final next = await showDialog<MenuOption>(
                      context: context,
                      builder: (_) => const _MenuDishDialog(MenuOption('')),
                    );
                    if (next != null && mounted) {
                      setState(() {
                        if (selected.length < 3) selected.add(options.length);
                        options.add(next);
                        result = null;
                      });
                    }
                  },
            icon: const Icon(Icons.add),
            label: const Text('Add a dish'),
          ),
        if (error != null) ...[ErrorState(error!), const SizedBox(height: 8)],
        PrimaryButton(
          'Compare selected dishes',
          onPressed: compare,
          busy: busy,
          icon: Icons.compare_arrows_rounded,
        ),
        if (busy) const LoadingState('Preparing menu estimates…'),
        if (result != null) ...[
          const SizedBox(height: 15),
          DecisionResults(
            result!,
            budget: widget.args.budget,
            choose: choose,
            onRetry: busy ? null : compare,
          ),
        ],
        const SizedBox(height: 14),
        const DisclaimerNotice(),
      ],
    ),
  );
}

class _MenuDishDialog extends StatefulWidget {
  const _MenuDishDialog(this.initial);
  final MenuOption initial;
  @override
  State<_MenuDishDialog> createState() => _MenuDishDialogState();
}

class _MenuDishDialogState extends State<_MenuDishDialog> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, portion, kcal;
  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.initial.name);
    portion = TextEditingController(text: widget.initial.portion);
    kcal = TextEditingController(text: widget.initial.kcal?.toString());
  }

  @override
  void dispose() {
    name.dispose();
    portion.dispose();
    kcal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit dish'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: name,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Dish name',
              counterText: '',
            ),
            validator: (v) => v!.trim().isEmpty ? 'Enter a dish name.' : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: portion,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Portion (optional)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: kcal,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Printed kcal (optional)',
            ),
            validator: (v) {
              final n = int.tryParse(v!.trim());
              return v.trim().isEmpty || (n != null && n >= 15 && n <= 6000)
                  ? null
                  : 'Enter 15–6,000 kcal.';
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      PrimaryButton(
        'Apply',
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(
              context,
              MenuOption(
                name.text.trim(),
                portion: portion.text.trim().isEmpty
                    ? null
                    : portion.text.trim(),
                kcal: int.tryParse(kcal.text.trim()),
              ),
            );
          }
        },
      ),
    ],
  );
}
