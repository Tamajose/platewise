import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/core_providers.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/presentation/session_state.dart';
import '../../../core/theme/plate_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../domain/voice.dart';
import 'capture_controller.dart';
import 'voice_controller.dart';

/// The small microphone at the end of the meal description. Tap to dictate,
/// tap again to stop and transcribe. The words land in the text field, where
/// they can be corrected like anything typed.
class DictationButton extends ConsumerWidget {
  const DictationButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceControllerProvider);
    final controller = ref.read(voiceControllerProvider.notifier);
    final demo = ref.watch(sessionRepositoryProvider).isDemo;
    final live = ref.watch(capabilitiesProvider).value?.liveSpeech == true;
    final busyElsewhere = ref.watch(
      captureControllerProvider.select((s) => s.busy),
    );

    if (voice.busy) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (live) {
      return IconButton(
        onPressed: busyElsewhere
            ? null
            : voice.listening
            ? controller.stop
            : controller.start,
        tooltip: voice.listening
            ? context.tr('Stop and transcribe')
            : context.tr('Dictate with your voice'),
        icon: Icon(
          voice.listening ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
          color: voice.listening ? context.palette.red : context.palette.forest,
        ),
      );
    }
    if (demo) {
      return IconButton(
        onPressed: busyElsewhere
            ? null
            : () => ref
                  .read(captureControllerProvider.notifier)
                  .useTranscript(
                    context.tr('One cup of rice and a bowl of dal'),
                    context.language.code,
                  ),
        tooltip: context.tr('Use sample transcript'),
        icon: Icon(Icons.mic_none_rounded, color: context.palette.forest),
      );
    }
    return IconButton(
      onPressed: null,
      tooltip: context.tr(
        'Live transcription is unavailable. Type the description to continue.',
      ),
      icon: const Icon(Icons.mic_off_outlined),
    );
  }
}

/// What the person needs to know while dictating: that it is recording, or why
/// it could not.
class DictationStatus extends ConsumerWidget {
  const DictationStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceControllerProvider);
    return SmoothSize(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (voice.listening)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.fiber_manual_record,
                      size: 12,
                      color: context.palette.red,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Recording · stops after {p0} seconds. Say only the foods and portions.',
                          {'p0': maxVoiceSeconds},
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (voice.busy) LoadingState(context.tr('Preparing voice entry…')),
          if (voice.error != null) ...[
            const SizedBox(height: 8),
            ErrorState(voice.error!),
          ],
        ],
      ),
    );
  }
}
