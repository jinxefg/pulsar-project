import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../media/capture.dart';
import '../models/models.dart';
import '../theme.dart';

// ── Shared helpers ─────────────────────────────────────────────────────────

int keepsakeBytes(List<Attachment> a) =>
    a.fold(0, (sum, x) => sum + x.byteLength);

String _mmss(int ms) {
  final s = (ms / 1000).round();
  final m = s ~/ 60;
  final r = s % 60;
  return '$m:${r.toString().padLeft(2, '0')}';
}

/// Envelope-level metadata for a sealed letter: how many keepsakes wait
/// inside, never what they are. "2 photos · a voice note".
String keepsakeSummary(Letter l) {
  final parts = <String>[];
  if (l.photoCount == 1) parts.add('a photo');
  if (l.photoCount > 1) parts.add('${l.photoCount} photos');
  if (l.voiceCount == 1) parts.add('a voice note');
  if (l.voiceCount > 1) parts.add('${l.voiceCount} voice notes');
  return parts.join(' · ');
}

// ── Sealed-shelf indicator (metadata only, never content) ────────────────────

/// A quiet line on a sealed envelope saying something waits inside — a count,
/// like the sealed-letter count itself. Not a peek.
class SealedKeepsakeLine extends StatelessWidget {
  const SealedKeepsakeLine({super.key, required this.letter, this.onPaper = true});

  final Letter letter;

  /// Envelopes ink onto cream (dark text); elsewhere use the night palette.
  final bool onPaper;

  @override
  Widget build(BuildContext context) {
    if (!letter.hasAttachments) return const SizedBox.shrink();
    final color = onPaper ? PPalette.inkFaded : PPalette.faded;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(letter.photoCount > 0 ? Icons.attachment : Icons.mic_none,
              size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text('Sealed inside: ${keepsakeSummary(letter)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ── Write-time editor ────────────────────────────────────────────────────────

/// The keepsake row under the paper: add a photo, record a voice note, and
/// see what you've attached before you seal. You're the author here, pre-seal,
/// so thumbnails are fine — the no-peek rule starts at the seal.
class AttachmentEditor extends StatelessWidget {
  const AttachmentEditor({
    super.key,
    required this.attachments,
    required this.onChanged,
  });

  final List<Attachment> attachments;
  final ValueChanged<List<Attachment>> onChanged;

  bool get _budgetLeft => keepsakeBytes(attachments) < kAttachmentBudgetBytes;

  void _add(BuildContext context, Attachment a) {
    if (keepsakeBytes(attachments) + a.byteLength > kAttachmentBudgetBytes) {
      _say(context, 'That would make this letter too heavy to seal. Try '
          'fewer or smaller keepsakes.');
      return;
    }
    onChanged([...attachments, a]);
  }

  void _remove(Attachment a) =>
      onChanged(attachments.where((x) => x.id != a.id).toList());

  static void _say(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _onPhoto(BuildContext context) async {
    if (attachments.where((a) => a.kind == AttachmentKind.photo).length >=
        kMaxPhotos) {
      _say(context, 'Up to $kMaxPhotos photos on a letter.');
      return;
    }
    final fromCamera = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: PPalette.dusk,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined,
                  color: PPalette.starlight),
              title: const Text('Take a photo',
                  style: TextStyle(color: PPalette.starlight)),
              onTap: () => Navigator.pop(context, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: PPalette.starlight),
              title: const Text('Choose from library',
                  style: TextStyle(color: PPalette.starlight)),
              onTap: () => Navigator.pop(context, false),
            ),
          ],
        ),
      ),
    );
    if (fromCamera == null || !context.mounted) return;
    try {
      final a = await capturePhoto(fromCamera: fromCamera);
      if (a != null && context.mounted) _add(context, a);
    } catch (e) {
      if (context.mounted) _say(context, "Couldn't add that photo.");
    }
  }

  Future<void> _onVoice(BuildContext context) async {
    if (attachments.where((a) => a.kind == AttachmentKind.voice).length >=
        kMaxVoiceNotes) {
      _say(context, 'Up to $kMaxVoiceNotes voice notes on a letter.');
      return;
    }
    final a = await showModalBottomSheet<Attachment>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: PPalette.dusk,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => const RecordSheet(),
    );
    if (a != null && context.mounted) _add(context, a);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _budgetLeft ? () => _onPhoto(context) : null,
              icon: const Icon(Icons.add_a_photo_outlined, size: 18),
              style: _outline,
              label: const Text('Photo'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: _budgetLeft ? () => _onVoice(context) : null,
              icon: const Icon(Icons.mic_none, size: 18),
              style: _outline,
              label: const Text('Voice'),
            ),
          ],
        ),
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final a in attachments)
                _Chip(attachment: a, onRemove: () => _remove(a)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'They seal with the letter — hidden until it\'s opened.',
            style: const TextStyle(color: PPalette.faded, fontSize: 12),
          ),
        ],
      ],
    );
  }

  ButtonStyle get _outline => OutlinedButton.styleFrom(
        foregroundColor: PPalette.starlight,
        side: const BorderSide(color: PPalette.seam),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}

/// A single attached keepsake in the editor: photo thumbnail or voice pill,
/// each with a corner remove button.
class _Chip extends StatelessWidget {
  const _Chip({required this.attachment, required this.onRemove});

  final Attachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isPhoto = attachment.kind == AttachmentKind.photo;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: isPhoto ? 68 : null,
          height: 68,
          padding: isPhoto ? null : const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: PPalette.night,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PPalette.seam),
            image: isPhoto
                ? DecorationImage(
                    image: MemoryImage(attachment.bytes), fit: BoxFit.cover)
                : null,
          ),
          child: isPhoto
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.graphic_eq,
                        color: PPalette.pulse, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      attachment.durationMs != null
                          ? _mmss(attachment.durationMs!)
                          : 'Voice',
                      style: const TextStyle(color: PPalette.starlight),
                    ),
                  ],
                ),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              decoration: const BoxDecoration(
                color: PPalette.dusk, shape: BoxShape.circle),
              padding: const EdgeInsets.all(2),
              child: const Icon(Icons.close, size: 16, color: PPalette.faded),
            ),
          ),
        ),
      ],
    );
  }
}

/// The recording sheet: starts on open, ticks a live timer, auto-stops at the
/// length cap, and pops the finished [Attachment] on Stop (or nothing on
/// Cancel / denied permission).
class RecordSheet extends StatefulWidget {
  const RecordSheet({super.key});

  @override
  State<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<RecordSheet> {
  VoiceRecording? _rec;
  Timer? _ticker;
  Duration _elapsed = Duration.zero;
  String? _error;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    try {
      final rec = await VoiceRecording.start();
      if (rec == null) {
        setState(() => _error = 'Microphone permission is off. Turn it on to '
            'record a voice note.');
        return;
      }
      _rec = rec;
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (!mounted) return;
        setState(() => _elapsed = rec.elapsed);
        if (_elapsed >= VoiceRecording.maxDuration) _finish();
      });
    } catch (e) {
      if (mounted) setState(() => _error = "Couldn't reach the microphone.");
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();
    final a = await _rec?.stop();
    if (mounted) Navigator.pop(context, a);
  }

  Future<void> _cancel() async {
    _ticker?.cancel();
    await _rec?.cancel();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    // If the sheet is torn down without a decision, don't leave the mic hot.
    if (!_finishing) _rec?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            const Icon(Icons.mic_off_outlined,
                color: PPalette.faded, size: 32),
            const SizedBox(height: 14),
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: PPalette.faded, height: 1.5)),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close',
                  style: TextStyle(color: PPalette.pulse)),
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const _RecDot(),
                const SizedBox(width: 10),
                Text('Recording…',
                    style: const TextStyle(
                        fontFamily: 'Lora',
                        fontSize: 20,
                        color: PPalette.starlight)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${_mmss(_elapsed.inMilliseconds)} '
              '/ ${_mmss(VoiceRecording.maxDuration.inMilliseconds)}',
              style: const TextStyle(color: PPalette.faded, fontSize: 14),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: _finishing ? null : _cancel,
                  child: const Text('Discard',
                      style: TextStyle(color: PPalette.faded)),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: (_rec == null || _finishing) ? null : _finish,
                  icon: const Icon(Icons.stop, size: 18),
                  label: const Text('Keep it'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RecDot extends StatefulWidget {
  const _RecDot();
  @override
  State<_RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<_RecDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 1.0).animate(_c),
      child: Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(
            color: PPalette.pulse, shape: BoxShape.circle),
      ),
    );
  }
}

// ── Reveal, on the opened letter ─────────────────────────────────────────────

/// The keepsakes as they come out with an opened letter: photos first, then
/// any voice notes as players. Only ever mounted from [LetterPage], which is
/// only reachable once the seal is broken.
class OpenedKeepsakes extends StatelessWidget {
  const OpenedKeepsakes({super.key, required this.attachments});

  final List<Attachment> attachments;

  @override
  Widget build(BuildContext context) {
    final photos =
        attachments.where((a) => a.kind == AttachmentKind.photo).toList();
    final voices =
        attachments.where((a) => a.kind == AttachmentKind.voice).toList();
    if (photos.isEmpty && voices.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        for (final p in photos) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(p.bytes, fit: BoxFit.contain),
          ),
          const SizedBox(height: 12),
        ],
        for (final v in voices) ...[
          VoiceNotePlayer(attachment: v),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// A sealed voice note, played back on open. audioplayers over the raw bytes,
/// with a scrub bar and the same warm palette as the paper.
class VoiceNotePlayer extends StatefulWidget {
  const VoiceNotePlayer({super.key, required this.attachment});

  final Attachment attachment;

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription>[];
  bool _playing = false;
  Duration _pos = Duration.zero;
  Duration _total = Duration.zero;

  @override
  void initState() {
    super.initState();
    final ms = widget.attachment.durationMs;
    if (ms != null) _total = Duration(milliseconds: ms);
    _subs.add(_player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    }));
    _subs.add(_player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _pos = p);
    }));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (mounted && d > Duration.zero) setState(() => _total = d);
    }));
    _subs.add(_player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _pos = Duration.zero);
    }));
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
      } else {
        if (_pos == Duration.zero || _pos >= _total) {
          await _player.play(BytesSource(widget.attachment.bytes,
              mimeType: widget.attachment.mime));
        } else {
          await _player.resume();
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't play that voice note.")));
      }
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = _total.inMilliseconds == 0 ? 1 : _total.inMilliseconds;
    final frac = (_pos.inMilliseconds / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: PPalette.paperShade,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PPalette.pulse.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _toggle,
            icon: Icon(_playing ? Icons.pause_circle : Icons.play_circle,
                color: PPalette.pulseInk, size: 34),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Voice note',
                    style: TextStyle(
                        fontFamily: 'Lora',
                        color: PPalette.ink,
                        fontSize: 15)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 4,
                    backgroundColor: PPalette.ink.withValues(alpha: 0.12),
                    color: PPalette.pulseInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _mmss(_playing || _pos > Duration.zero
                ? _pos.inMilliseconds
                : _total.inMilliseconds),
            style: const TextStyle(color: PPalette.inkFaded, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
