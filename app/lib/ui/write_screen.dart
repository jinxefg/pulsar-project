import 'package:flutter/material.dart';

import '../models/models.dart';
import '../store/store.dart';
import '../theme.dart';
import 'attachments.dart';
import 'night_sky.dart';
import 'seal_ceremony.dart';
import 'stationery.dart';

/// The front door. Pulsar leads with the writing ritual (Allysa's call):
/// a sheet of paper, your honest voice, and a seal at the end of it.
class WriteScreen extends StatefulWidget {
  const WriteScreen({super.key, required this.store});

  final PulsarStore store;

  @override
  State<WriteScreen> createState() => _WriteScreenState();
}

class _WriteScreenState extends State<WriteScreen> {
  final _body = TextEditingController();
  final _envelope = TextEditingController();
  List<Attachment> _attachments = const [];
  bool _writing = false;

  @override
  void dispose() {
    _body.dispose();
    _envelope.dispose();
    super.dispose();
  }

  // Words OR keepsakes are enough to seal — a photo and a voice note make a
  // letter too, even wordless.
  bool get _hasWords => _body.text.trim().isNotEmpty;
  bool get _sealable => _hasWords || _attachments.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return NightSky(
      seed: 7,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Pulsar')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              const Text(
                'A letter to future you',
                style: TextStyle(
                  fontFamily: 'Lora',
                  fontSize: 28,
                  color: PPalette.starlight,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Write it honestly — no one reads it but the person '
                'you\'ll be. Seal it, and it stays sealed until it arrives.',
                style: TextStyle(color: PPalette.faded, height: 1.5),
              ),
              const SizedBox(height: 20),
              // The paper. Cream against the night — the one bright thing
              // here, floating a little above the dark. Fresh from the
              // drawer: grained, uncreased, the letterhead's little star.
              Stationery(
                seed: 3,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Letterhead(),
                    const SizedBox(height: 10),
                    Text(
                      prettyDate(DateTime.now()),
                      style: const TextStyle(
                        fontFamily: 'Lora',
                        fontStyle: FontStyle.italic,
                        color: PPalette.inkFaded,
                      ),
                    ),
                    TextField(
                      controller: _body,
                      onChanged: (_) {
                        if (_writing != _hasWords) {
                          setState(() => _writing = _hasWords);
                        }
                      },
                      maxLines: null,
                      minLines: 10,
                      style: letterBody,
                      cursorColor: PPalette.ink,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Dear future me,',
                        hintStyle: TextStyle(
                          fontFamily: 'Lora',
                          fontSize: 17,
                          color: PPalette.inkFaded,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _envelope,
                style: const TextStyle(color: PPalette.starlight),
                decoration: InputDecoration(
                  labelText: 'On the envelope (optional)',
                  helperText:
                      'The one line you\'ll see while it waits, sealed.',
                  helperStyle: const TextStyle(color: PPalette.faded),
                  labelStyle: const TextStyle(color: PPalette.faded),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: PPalette.seam),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: PPalette.pulse),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // Keepsakes — a photo, your own voice — sealed in with the words.
              AttachmentEditor(
                attachments: _attachments,
                onChanged: (next) => setState(() => _attachments = next),
              ),
              const SizedBox(height: 20),
              // The seal glows awake once there's something worth keeping.
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: _sealable
                      ? [
                          BoxShadow(
                            color: PPalette.pulse.withValues(alpha: 0.30),
                            blurRadius: 26,
                            spreadRadius: 1,
                          ),
                        ]
                      : const [],
                ),
                child: FilledButton.icon(
                  onPressed: _sealable ? _startSeal : null,
                  icon: const Icon(Icons.mail_lock_outlined),
                  label: const Text('Seal this letter'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startSeal() async {
    final choice = await showModalBottomSheet<_SealChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PPalette.dusk,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => const _SealSheet(),
    );
    if (choice == null || !mounted) return;

    // The ceremony carries it from here: confirm, stamp, rise, gone.
    final sealed = await showSealCeremony(
      context,
      store: widget.store,
      kind: choice.kind,
      body: _body.text.trim(),
      envelopeNote: _envelope.text,
      deliverOn: choice.deliverOn,
      condition: choice.condition,
      attachments: _attachments,
    );
    if (sealed != true || !mounted) return;

    _body.clear();
    _envelope.clear();
    setState(() {
      _attachments = const [];
      _writing = false;
    });
    FocusScope.of(context).unfocus();
  }
}

class _SealChoice {
  const _SealChoice.date(this.deliverOn)
      : kind = SealKind.date,
        condition = null;
  const _SealChoice.warm(this.condition)
      : kind = SealKind.warm,
        deliverOn = null;

  final SealKind kind;
  final DateTime? deliverOn;
  final String? condition;
}

/// Pick the seal: a day it arrives, or the day you'll need it.
class _SealSheet extends StatefulWidget {
  const _SealSheet();

  @override
  State<_SealSheet> createState() => _SealSheetState();
}

class _SealSheetState extends State<_SealSheet> {
  static const warmPresets = [
    'you feel worthless',
    'you can\'t sleep',
    'you want to quit',
    'you miss who you were',
  ];

  final _customCondition = TextEditingController();

  @override
  void dispose() {
    _customCondition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('When should it find you?',
              style: TextStyle(
                  fontFamily: 'Lora', fontSize: 20, color: PPalette.starlight)),
          const SizedBox(height: 16),
          const Text('ON A DATE',
              style: TextStyle(
                  color: PPalette.pulse, fontSize: 12, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _dateChip(context, 'In a month',
                  DateTime(now.year, now.month + 1, now.day)),
              _dateChip(context, 'In 6 months',
                  DateTime(now.year, now.month + 6, now.day)),
              _dateChip(context, 'In a year',
                  DateTime(now.year + 1, now.month, now.day)),
              ActionChip(
                label: const Text('Pick a day…'),
                labelStyle: const TextStyle(color: PPalette.starlight),
                backgroundColor: PPalette.night,
                side: const BorderSide(color: PPalette.seam),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: now.add(const Duration(days: 1)),
                    lastDate: DateTime(now.year + 50),
                    initialDate: DateTime(now.year, now.month + 1, now.day),
                  );
                  if (picked != null && context.mounted) {
                    Navigator.pop(context, _SealChoice.date(picked));
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('OR: OPEN WHEN…',
              style: TextStyle(
                  color: PPalette.pulse, fontSize: 12, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in warmPresets)
                ActionChip(
                  label: Text(c),
                  labelStyle: const TextStyle(color: PPalette.starlight),
                  backgroundColor: PPalette.night,
                  side: const BorderSide(color: PPalette.seam),
                  onPressed: () => Navigator.pop(context, _SealChoice.warm(c)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _customCondition,
            style: const TextStyle(color: PPalette.starlight),
            decoration: InputDecoration(
              hintText: 'open when… (your own words)',
              hintStyle: const TextStyle(color: PPalette.faded),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: PPalette.seam),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: PPalette.pulse),
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.check, color: PPalette.pulse),
                onPressed: () {
                  final text = _customCondition.text.trim();
                  if (text.isNotEmpty) {
                    Navigator.pop(context, _SealChoice.warm(text));
                  }
                },
              ),
            ),
            onSubmitted: (text) {
              if (text.trim().isNotEmpty) {
                Navigator.pop(context, _SealChoice.warm(text.trim()));
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _dateChip(BuildContext context, String label, DateTime day) {
    return ActionChip(
      label: Text(label),
      labelStyle: const TextStyle(color: PPalette.starlight),
      backgroundColor: PPalette.night,
      side: const BorderSide(color: PPalette.seam),
      onPressed: () => Navigator.pop(context, _SealChoice.date(day)),
    );
  }
}
