import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../utils/voice_parser.dart';

/// A microphone button that listens for a voice utterance and calls [onResult]
/// with parsed expense fields when done.
///
/// Designed to sit inside [AddExpenseScreen]. The button shows listening state
/// and the live transcript while the user speaks.
class VoiceInputButton extends StatefulWidget {
  const VoiceInputButton({super.key, required this.onResult});

  final void Function(VoiceParseResult result) onResult;

  @override
  State<VoiceInputButton> createState() => _VoiceInputButtonState();
}

class _VoiceInputButtonState extends State<VoiceInputButton>
    with SingleTickerProviderStateMixin {
  final _stt = SpeechToText();

  bool _available = false;
  bool _listening = false;
  String _transcript = '';

  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _init();
  }

  Future<void> _init() async {
    final ok = await _stt.initialize();
    if (mounted) setState(() => _available = ok);
  }

  Future<void> _toggle() async {
    if (_listening) {
      await _stt.stop();
      _finish();
      return;
    }

    setState(() {
      _listening = true;
      _transcript = '';
    });

    await _stt.listen(
      onResult: (result) {
        setState(() => _transcript = result.recognizedWords);
        if (result.finalResult) _finish();
      },
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 2),
      listenOptions: SpeechListenOptions(partialResults: true),
    );
  }

  void _finish() {
    setState(() => _listening = false);
    if (_transcript.isNotEmpty) {
      final parsed = parseVoiceTranscript(_transcript);
      widget.onResult(parsed);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _stt.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ScaleTransition(
          scale: _listening ? _pulseAnim : const AlwaysStoppedAnimation(1.0),
          child: GestureDetector(
            onTap: _toggle,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: _listening
                    ? theme.colorScheme.error
                    : theme.colorScheme.primaryContainer,
                shape: BoxShape.circle,
                boxShadow: _listening
                    ? [
                        BoxShadow(
                          color: theme.colorScheme.error.withAlpha(80),
                          blurRadius: 16,
                          spreadRadius: 4,
                        )
                      ]
                    : null,
              ),
              child: Icon(
                _listening ? Icons.stop : Icons.mic,
                color: _listening
                    ? Colors.white
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
        if (_listening && _transcript.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '"$_transcript"',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[500],
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}
