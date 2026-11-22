import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/models.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool form = false, busy = false;
  String? error;
  Future<void> sample() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(repositoryProvider).sampleDay();
      ref.invalidate(overviewProvider);
      await ref.read(overviewProvider.future);
      if (mounted) context.go('/today');
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(repositoryProvider).demo;
    return Scaffold(
      appBar: AppBar(
        title: const Wordmark(),
        actions: [
          if (demo)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(child: IndicatorTag('Demo mode')),
            ),
        ],
      ),
      body: form
          ? ProfileForm(onSaved: () => context.go('/today'))
          : PageScroll(
              children: [
                const FoodPicture(editorial: true, height: 218),
                const SizedBox(height: 24),
                const PageHeading(
                  'Decide before you eat',
                  detail: 'Compare meals, review what’s on your plate, and keep a simple daily log.',
                ),
                const SizedBox(height: 24),
                const Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _WelcomeFeature(
                        Icons.compare_arrows_rounded,
                        'Compare meal options',
                        'Find the option that fits your chosen budget.',
                      ),
                      SizedBox(height: 16),
                      _WelcomeFeature(
                        Icons.restaurant_menu_rounded,
                        'Log what you eat',
                        'Review the portion and range before anything is saved.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const DisclaimerNotice(),
                const SizedBox(height: 20),
                if (error != null) ...[
                  ErrorState(error!),
                  const SizedBox(height: 8),
                ],
                PrimaryButton(
                  'Set up my profile',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: busy ? null : () => setState(() => form = true),
                ),
                if (!demo)
                  TextButton(
                    onPressed: () => context.push('/account?mode=signin'),
                    child: const Text('Sign in to an existing account'),
                  ),
                if (demo) ...[
                  const SizedBox(height: 9),
                  SecondaryButton(
                    'Explore a sample day',
                    onPressed: busy ? null : sample,
                  ),
                ],
                const SizedBox(height: 7),
                if (demo)
                  Text(
                    'Sample meals stay in this local demo.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: PlateColors.muted),
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
    );
  }
}

class _WelcomeFeature extends StatelessWidget {
  const _WelcomeFeature(this.icon, this.title, this.detail);
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconTile(icon),
      const SizedBox(width: 13),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text(
              detail,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: PlateColors.muted),
            ),
          ],
        ),
      ),
    ],
  );
}

class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, this.initial, required this.onSaved});
  final Profile? initial;
  final VoidCallback onSaved;
  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController height, weight, target, zone, water;
  late String units, language;
  bool applies = false, busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    units = p?.units ?? 'metric';
    language = p?.language ?? 'en';
    height = TextEditingController(text: p?.displayHeight.toStringAsFixed(1));
    weight = TextEditingController(text: p?.displayWeight.toStringAsFixed(1));
    target = TextEditingController(text: p?.target?.toString());
    zone = TextEditingController(text: p?.zone ?? 'Asia/Dhaka');
    water = TextEditingController(text: (p?.waterGoal ?? 2000).toString());
    applies = p?.target != null;
  }

  @override
  void dispose() {
    height.dispose();
    weight.dispose();
    target.dispose();
    zone.dispose();
    water.dispose();
    super.dispose();
  }

  double? input(TextEditingController c) {
    final val = double.tryParse(c.text.trim());
    return val != null && val.isFinite ? val : null;
  }

  double? get cm => input(height) == null
      ? null
      : input(height)! * (units == 'us' ? 2.54 : 1);
  double? get kg => input(weight) == null
      ? null
      : input(weight)! * (units == 'us' ? .45359237 : 1);
  bool get validBody =>
      cm != null &&
      kg != null &&
      cm! >= 100 &&
      cm! <= 250 &&
      kg! >= 30 &&
      kg! <= 350;
  void changeUnits(String next) {
    if (units == next) return;
    final priorCm = cm, priorKg = kg;
    setState(() {
      units = next;
      if (priorCm != null) {
        height.text = (next == 'us' ? priorCm / 2.54 : priorCm).toStringAsFixed(
          2,
        );
      }
      if (priorKg != null) {
        weight.text = (next == 'us' ? priorKg / .45359237 : priorKg)
            .toStringAsFixed(2);
      }
    });
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    if (target.text.trim().isNotEmpty && !applies) {
      setState(
        () => error = 'Confirm that adult target-setting applies to you, or leave the target blank.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .saveProfile(
            Profile(
              height: (cm! * 10).round() / 10,
              weight: (kg! * 10).round() / 10,
              target: int.tryParse(target.text.trim()),
              units: units,
              zone: zone.text.trim(),
              language: language,
              waterGoal: int.parse(water.text.trim()),
              correctionConsent: widget.initial?.correctionConsent ?? false,
            ),
            targetConfirmed: applies,
          );
      ref.invalidate(overviewProvider);
      await ref.read(overviewProvider.future);
      if (mounted) widget.onSaved();
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: PageScroll(
      children: [
        PageHeading(
          widget.initial == null ? 'Set up your profile' : 'Edit your profile',
          detail: 'Choose the units and local day for your log. You can add a daily target if it suits you.',
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<String>(
          initialValue: units,
          decoration: const InputDecoration(labelText: 'Measurement units'),
          items: const [
            DropdownMenuItem(value: 'metric', child: Text('Metric · cm / kg')),
            DropdownMenuItem(value: 'us', child: Text('US · in / lb')),
          ],
          onChanged: busy ? null : (v) => changeUnits(v!),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: height,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: units == 'us' ? 'Height (in)' : 'Height (cm)',
          ),
          validator: (_) => cm == null || cm! < 100 || cm! > 250
              ? (units == 'us'
                    ? 'Enter 39.38–98.42 inches.'
                    : 'Enter 100–250 cm.')
              : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: weight,
          onChanged: (_) => setState(() {}),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: units == 'us' ? 'Weight (lb)' : 'Weight (kg)',
          ),
          validator: (_) => kg == null || kg! < 30 || kg! > 350
              ? (units == 'us' ? 'Enter 66.14–771.61 lb.' : 'Enter 30–350 kg.')
              : null,
        ),
        if (validBody) ...[
          const SizedBox(height: 12),
          Surface(
            color: PlateColors.sage,
            child: Text(
              'BMI ${(kg! / ((cm! / 100) * (cm! / 100))).toStringAsFixed(1)} · BMI is a screening measure and does not determine calorie needs.',
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextFormField(
          controller: zone,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'IANA timezone',
            hintText: 'Asia/Dhaka',
            counterText: '',
          ),
          validator: (_) {
            try {
              tz.getLocation(zone.text.trim());
              return null;
            } catch (_) {
              return 'Enter an IANA timezone such as Asia/Dhaka.';
            }
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: target,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Daily target (kcal, optional)',
            errorMaxLines: 5,
          ),
          validator: (v) => v!.trim().isEmpty
              ? null
              : int.tryParse(v.trim()) == null
              ? 'Enter a whole number.'
              : targetError(int.parse(v.trim())),
        ),
        const SizedBox(height: 8),
        const Text(
          'If you’re under 18, pregnant or breastfeeding, have eating-disorder concerns, or need an individualized nutrition plan, continue without a target and ask a qualified professional.',
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: applies,
          onChanged: busy ? null : (v) => setState(() => applies = v ?? false),
          title: const Text('Adult target-setting is appropriate for me.'),
        ),
        if (widget.initial != null) ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: water,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Water goal (ml)'),
            validator: (v) {
              final val = int.tryParse(v!.trim());
              return val == null || val < 500 || val > 5000
                  ? 'Enter a goal between 500 and 5,000 ml.'
                  : null;
            },
          ),
        ],
        const SizedBox(height: 14),
        if (ref.watch(capabilitiesProvider).value?.banglaText == true) ...[
          DropdownButtonFormField<String>(
            initialValue: language,
            decoration: const InputDecoration(
              labelText: 'Preferred analysis language',
            ),
            items: const [
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'bn', child: Text('Bangla')),
            ],
            onChanged: busy ? null : (v) => setState(() => language = v!),
          ),
          const SizedBox(height: 8),
        ],
        const DisclaimerNotice(),
        const SizedBox(height: 16),
        if (error != null) ...[ErrorState(error!), const SizedBox(height: 10)],
        PrimaryButton(
          widget.initial == null ? 'Continue to Today' : 'Save profile',
          onPressed: save,
          busy: busy,
        ),
      ],
    ),
  );
}
