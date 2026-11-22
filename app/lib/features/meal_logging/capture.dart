import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';

import '../../core/models.dart';
import '../../core/networking/demo_foods.dart';
import '../../core/networking/repository.dart';
import '../../core/theme/plate_theme.dart';
import '../../core/widgets/plate_widgets.dart';
import 'review.dart';
import 'voice_input.dart';

Future<Uint8List?> pickFoodPhoto(ImageSource source) async {
  try {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1800,
      maxHeight: 1800,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    if (image == null) return null;
    if (await image.length() > 14 * 1024 * 1024) {
      throw const PlateError(
        'Choose a smaller photo up to 14 MB before compression.',
      );
    }
    final result = await compute(_preparePhoto, await image.readAsBytes());
    if (result == null || result.length > 5 * 1024 * 1024) {
      throw const PlateError(
        'Could not prepare this photo. Try JPEG, PNG or WebP.',
      );
    }
    return result;
  } on PlateError {
    rethrow;
  } on Object {
    throw const PlateError(
      'Photo access is unavailable. Check camera or gallery permissions, or enter your meal as text.',
    );
  }
}

Uint8List? _preparePhoto(Uint8List source) {
  var image = im.decodeImage(source);
  if (image == null) return null;
  image = im.bakeOrientation(image);
  if (image.width > 1500 || image.height > 1500) {
    image = image.width >= image.height
        ? im.copyResize(image, width: 1500)
        : im.copyResize(image, height: 1500);
  }
  final clean = im.Image(
    width: image.width,
    height: image.height,
    numChannels: 3,
  );
  im.compositeImage(clean, image);
  return im.encodeJpg(clean, quality: 84);
}

Future<ImageSource?> choosePhotoSource(BuildContext context) =>
    showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Use camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

enum CaptureMethod { photo, text, voice }

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key});
  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  final description = TextEditingController();
  CaptureMethod method = CaptureMethod.photo;
  Uint8List? photo;
  String? path, error;
  bool busy = false;
  String language = 'en';
  @override
  void dispose() {
    description.removeListener(changed);
    description.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    language = ref.read(overviewProvider).value?.profile?.language ?? "en";
    description.addListener(changed);
  }

  void changed() {
    if (mounted) setState(() {});
  }

  Future<void> choose(ImageSource source) async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      final bytes = await pickFoodPhoto(source);
      if (bytes == null || !mounted) return;
      setState(() => photo = bytes);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> analyze() async {
    final value = description.text.trim();
    if ((method == CaptureMethod.photo && photo == null) ||
        (method != CaptureMethod.photo && value.length < 2)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final repo = ref.read(repositoryProvider);
    final isPhoto = method == CaptureMethod.photo;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (isPhoto) path = await repo.upload(photo!);
      final draft = isPhoto
          ? await repo.analyzePhoto(path)
          : await repo.analyzeText(
              value,
              language,
              source: method == CaptureMethod.voice
                  ? MealSource.voice
                  : MealSource.text,
            );
      if (mounted) {
        path = null;
        final saved = await context.push<bool>(
          '/review',
          extra: ReviewArgs(draft, photo: isPhoto ? photo : null),
        );
        if (saved == true && mounted) context.pop();
      } else {
        await repo.discardPhoto(draft.imagePath);
      }
    } on Object catch (e) {
      var message = visibleError(e);
      if (path != null) {
        try {
          await repo.discardPhoto(path);
        } on Object {
          message += ' Photo cleanup may still be pending.';
        }
        path = null;
      }
      if (mounted) setState(() => error = message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sample() async {
    final saved = await context.push<bool>(
      '/review',
      extra: ReviewArgs(
        MealDraft(
          id: ids.v4(),
          source: MealSource.photo,
          items: const [DemoFoods.chicken, DemoFoods.dal],
          model: 'demo-fixtures',
          assumptions: const ['Illustrative meal using seeded portions.'],
        ),
        editorial: true,
      ),
    );
    if (saved == true && mounted) context.pop();
  }

  Future<void> manual() async {
    final saved = await context.push<bool>(
      '/review',
      extra: ReviewArgs(
        MealDraft(id: ids.v4(), source: MealSource.manual, items: const []),
        photo: photo,
      ),
    );
    if (saved == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final demo = ref.watch(repositoryProvider).demo;
    final capabilities = ref.watch(capabilitiesProvider).value;
    return Standalone(
      title: 'Log meal',
      body: PageScroll(
        children: [
          const PageHeading(
            'What did you eat?',
            detail: 'Review the foods and portions before adding a meal to your log.',
          ),
          const SizedBox(height: 17),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              for (final option in [
                (CaptureMethod.photo, 'Photo', Icons.photo_camera_outlined),
                (CaptureMethod.text, 'Text', Icons.edit_outlined),
                (CaptureMethod.voice, 'Voice', Icons.mic_none_rounded),
              ])
                ChoiceChip(
                  label: Text(option.$2),
                  avatar: Icon(option.$3, size: 18),
                  selected: method == option.$1,
                  onSelected: busy
                      ? null
                      : (_) => setState(() {
                          method = option.$1;
                          error = null;
                        }),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (method == CaptureMethod.photo) ...[
            if (photo != null)
              FoodPicture(bytes: photo)
            else
              const Surface(
                color: PlateColors.sage,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Column(
                    children: [
                      Icon(
                        Icons.add_a_photo_outlined,
                        color: PlateColors.forest,
                        size: 30,
                      ),
                      SizedBox(height: 8),
                      Text('Add a photo of your meal'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SecondaryButton(
                  photo == null ? 'Camera' : 'Retake',
                  icon: Icons.photo_camera_outlined,
                  onPressed: busy ? null : () => choose(ImageSource.camera),
                ),
                SecondaryButton(
                  photo == null ? 'Gallery' : 'Replace',
                  icon: Icons.photo_library_outlined,
                  onPressed: busy ? null : () => choose(ImageSource.gallery),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Keep people and personal information out of the photo.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: PlateColors.muted),
            ),
            if (demo) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                'Review sample photo estimate',
                onPressed: busy ? null : sample,
              ),
            ],
          ] else if (method == CaptureMethod.voice) ...[
            VoiceInput(
              transcript: description,
              setText: (text, locale) {
                language = locale;
                description.text = text.length > 600
                    ? text.substring(0, 600)
                    : text;
              },
              useText: () => setState(() => method = CaptureMethod.text),
            ),
          ] else ...[
            TextField(
              controller: description,
              enabled: !busy,
              minLines: 3,
              maxLines: 6,
              maxLength: 600,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Describe the meal',
                alignLabelWithHint: true,
                hintText: 'Example: 1 cup of rice and 1 bowl of dal',
              ),
            ),
            if (capabilities?.banglaText ?? false)
              DropdownButtonFormField<String>(
                initialValue: language,
                decoration: const InputDecoration(labelText: 'Input language'),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'bn', child: Text('Bangla')),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() => language = value!),
              ),
            if (demo)
              const DisclaimerNotice(
                text: 'Demo lookup supports a few sample dishes including rice, dal, khichuri and chicken tikka.',
              ),
          ],
          const SizedBox(height: 16),
          if (busy) const LoadingState('Preparing your meal estimate…'),
          if (error != null) ...[ErrorState(error!), const SizedBox(height: 9)],
          PrimaryButton(
            'Estimate meal',
            icon: Icons.auto_awesome_outlined,
            busy: busy,
            onPressed:
                (method == CaptureMethod.photo
                    ? photo != null
                    : description.text.trim().length >= 2)
                ? analyze
                : null,
          ),
          const SizedBox(height: 9),
          SecondaryButton(
            'Enter meal manually',
            icon: Icons.edit_note,
            onPressed: busy ? null : manual,
          ),
          const SizedBox(height: 14),
          const DisclaimerNotice(),
        ],
      ),
    );
  }
}
