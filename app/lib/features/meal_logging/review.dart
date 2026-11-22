import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';

class ReviewArgs {
  const ReviewArgs(
    this.draft, {
    this.photo,
    this.editorial = false,
    this.discardOnLeave = true,
  });
  final MealDraft draft;
  final Uint8List? photo;
  final bool editorial, discardOnLeave;
}

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen(this.args, {super.key});
  final ReviewArgs args;
  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late MealDraft draft;
  late PlateRepository repository;
  Future<String?>? image;
  String? error;
  bool busy = false, saved = false;
  @override
  void initState() {
    super.initState();
    repository = ref.read(repositoryProvider);
    draft = widget.args.draft;
    if (draft.isSaved && draft.imagePath != null) {
      image = repository.mealImage(draft.id);
    }
  }

  Future<void> discard() async {
    if (!widget.args.discardOnLeave ||
        saved ||
        draft.isSaved ||
        draft.imagePath == null) {
      return;
    }
    try {
      await repository.discardPhoto(draft.imagePath);
    } on Object {
      /* Periodic cleanup handles abandoned uploads. */
    }
  }

  Future<void> change([int? index]) async {
    final next = await showModalBottomSheet<FoodItem>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => FoodEstimateEditor(
        initial: index == null ? null : draft.items[index],
      ),
    );
    if (next == null || !mounted) return;
    final items = [...draft.items];
    if (index == null) {
      items.add(next);
    } else {
      items[index] = next;
    }
    setState(() {
      draft = draft.revise(items);
      error = null;
    });
  }

  Future<void> save() async {
    if (draft.items.isEmpty || draft.range.high > 20000) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await repository.saveMeal(draft);
      saved = true;
      if (!mounted) return;
      ref.invalidate(overviewProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(draft.isSaved ? 'Meal updated' : 'Meal added to Today'),
        ),
      );
      context.pop(true);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) discard();
    },
    child: Standalone(
      title: draft.isSaved ? 'Edit meal' : 'Review meal',
      bottom: PrimaryButton(
        draft.isSaved ? 'Save changes' : 'Confirm and log meal',
        icon: Icons.check_rounded,
        busy: busy,
        onPressed: draft.items.isNotEmpty && draft.range.high <= 20000
            ? save
            : null,
      ),
      body: PageScroll(
        children: [
          PageHeading(
            draft.isSaved ? 'Saved meal' : 'Check your estimate',
            detail: draft.isSaved
                ? 'Changes update your daily and weekly log.'
                : 'This draft enters your log when you confirm it.',
          ),
          const SizedBox(height: 14),
          if (widget.args.photo != null || widget.args.editorial) ...[
            FoodPicture(
              bytes: widget.args.photo,
              editorial: widget.args.editorial,
            ),
            const SizedBox(height: 12),
          ],
          if (image != null) ...[
            FutureBuilder<String?>(
              future: image,
              builder: (context, snapshot) => snapshot.hasError
                  ? const ErrorState('The saved photo could not be opened.')
                  : snapshot.connectionState == ConnectionState.waiting
                  ? const LoadingState('Loading your private photo…')
                  : FoodPicture(url: snapshot.data),
            ),
            const SizedBox(height: 12),
          ],
          Surface(
            color: PlateColors.sage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${draft.source.label} · estimated total',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 3),
                Text(
                  '${draft.range.label} kcal',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 7),
                ConfidenceBadge(draft.confidence),
                if (draft.model == 'demo-fixtures')
                  const Padding(
                    padding: EdgeInsets.only(top: 7),
                    child: Text('Illustrative demo estimate'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const DisclaimerNotice(),
          const SizedBox(height: 17),
          const SectionTitle('Foods and portions'),
          const SizedBox(height: 8),
          if (draft.items.isEmpty)
            const EmptyState(
              'Add a food',
              'Enter the portion and a calorie range from a label or your estimate.',
            ),
          for (var index = 0; index < draft.items.length; index++) ...[
            Surface(
              padding: const EdgeInsets.fromLTRB(12, 7, 4, 7),
              child: Row(
                children: [
                  Expanded(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(draft.items[index].name),
                      subtitle: Text(
                        '${draft.items[index].portion} · ${draft.items[index].range.label} kcal',
                      ),
                      onTap: busy ? null : () => change(index),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit ${draft.items[index].name}',
                    onPressed: busy ? null : () => change(index),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Remove ${draft.items[index].name}',
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            final next = [...draft.items]..removeAt(index);
                            draft = draft.revise(next);
                          }),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
          ],
          if (draft.items.length < 16)
            SecondaryButton(
              'Add food',
              icon: Icons.add,
              onPressed: busy ? null : () => change(),
            ),
          if (draft.items.isNotEmpty) ...[
            const SizedBox(height: 17),
            const SectionTitle('Nutrient estimates'),
            const SizedBox(height: 8),
            NutrientBreakdown(draft.items),
          ],
          if (draft.assumptions.isNotEmpty || draft.question != null) ...[
            const SizedBox(height: 17),
            const SectionTitle('Assumptions'),
            const SizedBox(height: 6),
            for (final entry in draft.assumptions)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $entry'),
              ),
            if (draft.question != null) Text(draft.question!),
          ],
          const SizedBox(height: 12),
          Text(
            draft.confidence == Confidence.low
                ? 'Low confidence means portions or composition are uncertain. Check details against what you ate.'
                : 'Medium confidence is an estimate with recognizable foods and plausible portions. Check it against what you ate.',
          ),
          if (draft.range.high > 20000)
            const ErrorState(
              'The total range exceeds the supported meal size. Check the entered quantities.',
            ),
          if (error != null) ...[const SizedBox(height: 8), ErrorState(error!)],
        ],
      ),
    ),
  );
}

class NutrientBreakdown extends StatelessWidget {
  const NutrientBreakdown(this.items, {super.key});
  final Iterable<FoodItem> items;
  @override
  Widget build(BuildContext context) {
    final data = nutrientTotals(items);
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final nutrient in Nutrient.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(nutrient.label)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      data[nutrient]!.value == null
                          ? 'Unavailable'
                          : '≈${number(double.parse(data[nutrient]!.value!.toStringAsFixed(1)))} ${nutrient.unit}  ·  ${data[nutrient]!.known}/${data[nutrient]!.total} items',
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class FoodEstimateEditor extends StatefulWidget {
  const FoodEstimateEditor({super.key, this.initial});
  final FoodItem? initial;
  @override
  State<FoodEstimateEditor> createState() => _FoodEstimateEditorState();
}

class _FoodEstimateEditorState extends State<FoodEstimateEditor> {
  final form = GlobalKey<FormState>();
  late TextEditingController name, amount, low, high;
  late String unit;
  bool customRange = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final f = widget.initial;
    name = TextEditingController(text: f?.name);
    amount = TextEditingController(text: f?.quantity.toString() ?? '1');
    low = TextEditingController(text: f?.range.low.toString());
    high = TextEditingController(text: f?.range.high.toString());
    unit = f?.unit ?? 'serving';
  }

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    low.dispose();
    high.dispose();
    super.dispose();
  }

  bool get replaced =>
      widget.initial == null ||
      widget.initial!.name != name.text.trim() ||
      widget.initial!.unit != unit;
  double? get quantity => double.tryParse(amount.text.trim());
  bool get validQuantity =>
      quantity != null &&
      quantity!.isFinite &&
      quantity! >= .001 &&
      quantity! <= 3000 &&
      (quantity! * 1000 - (quantity! * 1000).round()).abs() < .000001;
  void updatePortion() {
    if (!replaced && !customRange && validQuantity) {
      final f = widget.initial!.scale(quantity!);
      low.text = f.range.low.toString();
      high.text = f.range.high.toString();
    }
    setState(() {});
  }

  void clearForReplacement() {
    if (widget.initial != null && replaced && !customRange) {
      low.clear();
      high.clear();
    } else {
      updatePortion();
    }
    setState(() {});
  }

  void submit() {
    if (!form.currentState!.validate()) return;
    final l = int.parse(low.text.trim()), h = int.parse(high.text.trim());
    if (h < l) {
      setState(
        () => error = 'The high estimate must be at least the low estimate.',
      );
      return;
    }
    final item = !replaced && !customRange
        ? widget.initial!.scale(quantity!)
        : FoodItem(
            name: name.text.trim(),
            quantity: quantity!,
            unit: unit,
            range: CalorieRange(l, h),
            grams: unit == 'g' ? quantity : null,
          );
    if ((item.grams ?? 0) > 12000 ||
        Nutrient.values.any(
          (n) =>
              (item.nutrients[n] ?? 0) >
              [1000, 1500, 1000, 300, 50000][n.index],
        )) {
      setState(
        () => error = 'This portion is outside the supported estimate range. Check the quantity.',
      );
      return;
    }
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: AnimatedPadding(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 130),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.initial == null ? 'Add food' : 'Edit food and portion',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: name,
                maxLength: 100,
                onChanged: (_) => clearForReplacement(),
                decoration: const InputDecoration(
                  labelText: 'Food name',
                  counterText: '',
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Enter a food name.' : null,
              ),
              const SizedBox(height: 11),
              TextFormField(
                controller: amount,
                onChanged: (_) => updatePortion(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Quantity'),
                validator: (_) => validQuantity
                    ? null
                    : 'Enter 0.001 to 3,000 using up to three decimal places.',
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: unit,
                decoration: const InputDecoration(labelText: 'Portion unit'),
                items: [
                  for (final v in foodUnits)
                    DropdownMenuItem(value: v, child: Text(v)),
                ],
                onChanged: (value) {
                  unit = value!;
                  clearForReplacement();
                },
              ),
              const SizedBox(height: 11),
              for (final entry in [
                (low, 'Low estimate (kcal)'),
                (high, 'High estimate (kcal)'),
              ]) ...[
                TextFormField(
                  controller: entry.$1,
                  onChanged: (_) => customRange = true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: entry.$2),
                  validator: (v) {
                    final n = int.tryParse(v!.trim());
                    return n == null || n < 0 || n > 6000
                        ? 'Enter 0–6,000 kcal.'
                        : null;
                  },
                ),
                const SizedBox(height: 11),
              ],
              if (error != null) ...[
                ErrorState(error!),
                const SizedBox(height: 8),
              ],
              if (replaced && widget.initial != null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Enter a new range for this food or unit. Nutrients will be shown as unavailable.',
                  ),
                ),
              PrimaryButton('Apply food changes', onPressed: submit),
            ],
          ),
        ),
      ),
    ),
  );
}
