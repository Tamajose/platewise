import 'dart:async';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

import '../../core/networking/repository.dart';
import '../../core/widgets/plate_widgets.dart';
import 'audio_files.dart' if (dart.library.io) 'audio_files_native.dart';

class VoiceInput extends ConsumerStatefulWidget {
  const VoiceInput({
    super.key,
    required this.transcript,
    required this.setText,
    required this.useText,
  });
  final TextEditingController transcript;
  final void Function(String, String) setText;
  final VoidCallback useText;
  @override
  ConsumerState<VoiceInput> createState() => _VoiceInputState();
}

class _VoiceInputState extends ConsumerState<VoiceInput> {
  final recorder = AudioRecorder();
  Timer? timer;
  String? file, error;
  String locale = 'en', suffix = 'm4a', mime = 'audio/mp4';
  bool listening = false, busy = false;
  @override
  void dispose() {
    timer?.cancel();
    unawaited(closeRecorder());
    super.dispose();
  }

  Future<void> closeRecorder() async {
    try {
      await recorder.dispose();
    } finally {
      await forgetAudio(file);
    }
  }

  Future<void> start() async {
    setState(() {
      error = null;
      busy = true;
    });
    try {
      if (!await recorder.hasPermission()) {
        throw const PlateError(
          'Microphone permission was denied. Type your meal to continue.',
        );
      }
      var encoder = AudioEncoder.aacLc;
      if (kIsWeb) {
        final opus = await recorder.isEncoderSupported(AudioEncoder.opus);
        suffix = opus ? 'webm' : 'wav';
        mime = opus ? 'audio/webm' : 'audio/wav';
        encoder = opus ? AudioEncoder.opus : AudioEncoder.wav;
      }
      final path = await audioPath('platewise-${ids.v4()}.$suffix');
      file = path;
      await recorder.start(
        RecordConfig(
          encoder: encoder,
          sampleRate: 16000,
          bitRate: 64000,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted) {
        await recorder.cancel();
        await forgetAudio(path);
        return;
      }
      timer = Timer(const Duration(seconds: 40), stop);
      setState(() => listening = true);
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => error = e is PlateError
              ? e.message
              : 'Recording is unavailable here. Type your meal to continue.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stop() async {
    if (!listening || busy) return;
    timer?.cancel();
    final repo = ref.read(repositoryProvider);
    setState(() {
      busy = true;
      listening = false;
      error = null;
    });
    try {
      final recorded = await recorder.stop();
      if (recorded == null) {
        throw const PlateError(
          'No recording was captured. Try again or type your meal.',
        );
      }
      final audio = XFile(recorded);
      if (await audio.length() > 2 * 1024 * 1024) {
        throw const PlateError(
          'Use a recording under 2 MB, or type your meal.',
        );
      }
      final text = await repo.transcribe(
        await audio.readAsBytes(),
        'meal.$suffix',
        mime,
        locale,
      );
      if (mounted) widget.setText(text, locale);
    } on Object catch (e) {
      if (mounted) setState(() => error = visibleError(e));
    } finally {
      await forgetAudio(file);
      file = null;
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final caps = ref.watch(capabilitiesProvider).value;
    final allowLive = caps?.liveAi == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (caps?.banglaSpeech == true) ...[
          DropdownButtonFormField<String>(
            initialValue: locale,
            decoration: const InputDecoration(labelText: 'Recording language'),
            items: const [
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'bn', child: Text('Bangla')),
            ],
            onChanged: listening || busy
                ? null
                : (v) => setState(() => locale = v!),
          ),
          const SizedBox(height: 8),
        ] else
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Bangla speech is unavailable here. You can type food names in manual entry.',
            ),
          ),
        if (allowLive)
          SecondaryButton(
            listening ? 'Stop and transcribe' : 'Record voice note',
            onPressed: busy
                ? null
                : listening
                ? stop
                : start,
            icon: listening
                ? Icons.stop_circle_outlined
                : Icons.mic_none_rounded,
          )
        else if (repo.demo)
          SecondaryButton(
            'Use sample transcript',
            icon: Icons.mic_none_rounded,
            onPressed: () =>
                widget.setText('One cup of rice and a bowl of dal', 'en'),
          )
        else
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Live transcription is unavailable. Type the description to continue.',
            ),
          ),
        if (listening)
          const Padding(
            padding: EdgeInsets.only(top: 7),
            child: Text(
              'Recording · stops after 40 seconds. Say only the foods and portions.',
            ),
          ),
        if (busy) const LoadingState('Preparing voice entry…'),
        if (error != null) ...[const SizedBox(height: 8), ErrorState(error!)],
        const SizedBox(height: 10),
        TextField(
          controller: widget.transcript,
          minLines: 3,
          maxLines: 6,
          maxLength: 600,
          enabled: !listening && !busy,
          decoration: const InputDecoration(
            labelText: 'Review or type transcript',
            alignLabelWithHint: true,
          ),
        ),
        TextButton(
          onPressed: listening || busy ? null : widget.useText,
          child: const Text('Switch to typed entry'),
        ),
      ],
    );
  }
}
