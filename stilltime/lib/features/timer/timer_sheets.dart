import 'package:flutter/material.dart';
import '../../core/models/session.dart';
import '../../core/theme/design.dart';

Future<(int, int)?> showCustomIntervalSheet({
  required BuildContext context,
  required int initialFocusMinutes,
  required int initialBreakMinutes,
}) {
  var focusMins = initialFocusMinutes;
  var breakMins = initialBreakMinutes;
  const focusPresets = [15, 25, 45, 50, 60, 90];
  const breakPresets = [0, 5, 10, 15, 20];

  return showModalBottomSheet<(int, int)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          22,
          22,
          24 + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Focus timer',
                    style: TextStyle(
                      fontFamily: displayFont,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Focus length',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  brief(Duration(minutes: focusMins)),
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Slider(
              value: focusMins.toDouble().clamp(5, 180),
              min: 5,
              max: 180,
              divisions: 35,
              onChanged: (v) =>
                  setModalState(() => focusMins = (v / 5).round() * 5),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in focusPresets)
                  ChoiceChip(
                    label: Text('${m}m'),
                    selected: focusMins == m,
                    onSelected: (_) => setModalState(() => focusMins = m),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Break suggestion after',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  breakMins == 0 ? 'None' : '${breakMins}m',
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in breakPresets)
                  ChoiceChip(
                    label: Text(b == 0 ? 'None' : '${b}m'),
                    selected: breakMins == b,
                    onSelected: (_) => setModalState(() => breakMins = b),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, (focusMins, breakMins)),
              child: const Text('Apply timer'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<String?> showSessionNoteSheet({
  required BuildContext context,
  required Kind kind,
  required String initial,
  required bool isSavedSession,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _TextInputSheet(
    heading: isSavedSession ? 'Learning note' : 'Session note',
    label: 'What are you focusing on?',
    hint: kind == Kind.study
        ? 'e.g. SQL joins, 6 queries solved'
        : 'e.g. Auth fix, 2 PRs reviewed',
    initial: initial,
    maxLength: 60,
    submitLabel: 'Save note',
  ),
);

Future<String?> showNextStepSheet({
  required BuildContext context,
  required String initial,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _TextInputSheet(
    heading: 'Pick up next time',
    label: 'Next step (shown when you return)',
    hint: 'e.g. Retry self join query 7',
    initial: initial,
    maxLength: 80,
    submitLabel: 'Save next step',
  ),
);

class _TextInputSheet extends StatefulWidget {
  const _TextInputSheet({
    required this.heading,
    required this.label,
    required this.hint,
    required this.initial,
    required this.maxLength,
    required this.submitLabel,
  });

  final String heading;
  final String label;
  final String hint;
  final String initial;
  final int maxLength;
  final String submitLabel;

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        22,
        22,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.heading,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: widget.maxLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => Navigator.pop(context, v),
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: Text(widget.submitLabel),
          ),
        ],
      ),
    ),
  );
}
