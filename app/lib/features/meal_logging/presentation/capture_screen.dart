import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/domain/photo_picker.dart';
import '../../../core/presentation/review_args.dart';
import '../../../core/presentation/routes.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import 'capture_controller.dart';
import 'voice_controller.dart';
import 'voice_input.dart';
import '../../../core/l10n/l10n.dart';

/// Where a meal starts: a photo, or a description that can be typed or
/// dictated with the microphone at the end of the field.
class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key});

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  final description = TextEditingController();

  @override
  void dispose() {
    description.dispose();
    super.dispose();
  }

  CaptureController get controller =>
      ref.read(captureControllerProvider.notifier);

  Future<void> openReview(ReviewArgs args) async {
    final saved = await context.push<bool>(Routes.review, extra: args);
    if (saved == true && mounted) context.pop();
  }

  Future<void> estimate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final isPhoto = ref.read(captureControllerProvider).isPhoto;
    final photo = ref.read(captureControllerProvider).photo;
    final draft = await controller.estimate();
    if (draft == null || !mounted) return;
    await openReview(ReviewArgs(draft, photo: isPhoto ? photo : null));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(captureControllerProvider.select((s) => s.description), (
      _,
      next,
    ) {
      if (description.text != next) description.text = next;
    });
    final state = ref.watch(captureControllerProvider);
    final voice = ref.watch(voiceControllerProvider);
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final capabilities = ref.watch(capabilitiesProvider).value;
    final banglaEstimateUnavailable =
        !demo &&
        !state.isPhoto &&
        state.language == 'bn' &&
        capabilities?.banglaText == false;
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: context.palette.muted);
    final showEstimate = !state.isPhoto || state.photo != null || state.busy;
    return Standalone(
      title: context.tr('Log meal'),
      // The one action sits in a fixed bar, so it is in reach however long the
      // form gets. In photo mode it appears once there is a photo to estimate.
      bottom: showEstimate
          ? PrimaryButton(
              context.tr('Estimate meal'),
              icon: Icons.auto_awesome_outlined,
              busy: state.busy,
              onPressed: state.canEstimate && !banglaEstimateUnavailable
                  ? estimate
                  : null,
            )
          : null,
      body: PageScroll(
        children: [
          PageHeading(
            context.tr('What did you eat?'),
            detail: context.tr(
              'Review the foods and portions before adding a meal to your log.',
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<CaptureMethod>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: CaptureMethod.photo,
                label: Text(context.tr('Photo')),
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
              ),
              ButtonSegment(
                value: CaptureMethod.text,
                label: Text(context.tr('Describe')),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
            ],
            selected: {state.method},
            onSelectionChanged: state.busy
                ? null
                : (value) => controller.selectMethod(value.first),
          ),
          const SizedBox(height: 18),
          StateSwitcher(
            stateKey: state.isPhoto,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: state.isPhoto
                  ? [
                      if (state.photo != null) ...[
                        FoodPicture(bytes: state.photo, height: 240),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton.icon(
                              onPressed: state.busy
                                  ? null
                                  : () => controller.pickPhoto(
                                      PhotoSource.camera,
                                    ),
                              icon: const Icon(
                                Icons.photo_camera_outlined,
                                size: 18,
                              ),
                              label: Text(context.tr('Retake')),
                            ),
                            TextButton.icon(
                              onPressed: state.busy
                                  ? null
                                  : () => controller.pickPhoto(
                                      PhotoSource.gallery,
                                    ),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                              ),
                              label: Text(context.tr('Replace')),
                            ),
                          ],
                        ),
                      ] else
                        _CameraPanel(
                          busy: state.busy,
                          onCamera: () =>
                              controller.pickPhoto(PhotoSource.camera),
                          onGallery: () =>
                              controller.pickPhoto(PhotoSource.gallery),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        context.tr(
                          'Keep people and personal information out of the photo.',
                        ),
                        textAlign: TextAlign.center,
                        style: muted,
                      ),
                      if (demo) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: state.busy
                              ? null
                              : () => openReview(controller.sampleReview()!),
                          child: Text(
                            context.tr('Review sample photo estimate'),
                          ),
                        ),
                      ],
                    ]
                  : [
                      TextField(
                        controller: description,
                        enabled: !state.busy,
                        // Read-only, not disabled, so the microphone stays tappable.
                        readOnly: voice.listening || voice.busy,
                        onChanged: controller.setDescription,
                        minLines: 4,
                        maxLines: 8,
                        maxLength: maxDescriptionLength,
                        buildCounter: context.counterBuilder,
                        decoration: InputDecoration(
                          labelText: context.tr('Describe the meal'),
                          alignLabelWithHint: true,
                          hintText: context.tr(
                            'Example: 1 cup of rice and 1 bowl of dal',
                          ),
                          suffixIcon: const DictationButton(),
                        ),
                      ),
                      const DictationStatus(),
                      if (capabilities?.banglaText ?? false)
                        DropdownButtonFormField<String>(
                          key: ValueKey(state.language),
                          isExpanded: true,
                          initialValue: state.language,
                          decoration: InputDecoration(
                            labelText: context.tr('Input language'),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'en',
                              child: Text(context.tr('English')),
                            ),
                            DropdownMenuItem(
                              value: 'bn',
                              child: Text(context.tr('Bangla')),
                            ),
                          ],
                          onChanged: state.busy
                              ? null
                              : (value) => controller.setLanguage(value!),
                        ),
                      if (demo)
                        DisclaimerNotice(
                          text: context.tr(
                            'Demo lookup supports a few sample dishes including rice, dal, khichuri and chicken tikka.',
                          ),
                        ),
                    ],
            ),
          ),
          const SizedBox(height: 12),
          if (state.busy)
            LoadingState(context.tr('Preparing your meal estimate…')),
          if (state.error != null) ...[
            ErrorState(state.error!),
            const SizedBox(height: 9),
          ],
          if (banglaEstimateUnavailable)
            DisclaimerNotice(
              text: context.tr(
                'Bangla estimates are unavailable here. You can still enter the foods manually.',
              ),
            ),
          Center(
            child: TextButton.icon(
              onPressed: state.busy
                  ? null
                  : () => openReview(controller.manualReview()),
              icon: const Icon(Icons.edit_note),
              label: Text(context.tr('Enter meal manually')),
            ),
          ),
          const SizedBox(height: 10),
          const DisclaimerNotice(),
        ],
      ),
    );
  }
}

/// The empty photo state: one large camera button, with the gallery beside it
/// as a quieter choice. The camera opens the device's own camera screen.
class _CameraPanel extends StatelessWidget {
  const _CameraPanel({
    required this.busy,
    required this.onCamera,
    required this.onGallery,
  });
  final bool busy;
  final VoidCallback onCamera, onGallery;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Surface(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: busy ? null : onCamera,
              borderRadius: BorderRadius.circular(48),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: p.forest,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.photo_camera_rounded,
                        color: p.onForest,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('Camera'),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('Add a photo of your meal'),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: busy ? null : onGallery,
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(context.tr('Gallery')),
          ),
        ],
      ),
    );
  }
}
