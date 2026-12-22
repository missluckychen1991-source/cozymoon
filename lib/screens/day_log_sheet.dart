import 'package:flutter/material.dart';

import '../cycle/cycle_models.dart';
import '../cycle/cycle_store.dart';
import 'cycle_screen.dart' show shortDate;

/// Opens the log for [day]. Closing it any other way than Save (a tap
/// outside, a swipe, the back button) still keeps what she entered, with Undo.
Future<void> showDayLogSheet(
    BuildContext context, CycleController controller, DateTime day) async {
  final messenger = ScaffoldMessenger.of(context);
  final before = controller.logFor(day);
  DayLog? draft;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DayLogSheet(
        controller: controller, day: day, onChanged: (log) => draft = log),
  );
  final unsaved = draft;
  if (saved == true || unsaved == null) return;
  await controller.saveDay(unsaved);
  messenger.showSnackBar(SnackBar(
    content: const Text('Saved what you entered 💛'),
    action: SnackBarAction(
      label: 'Undo',
      onPressed: () => controller.saveDay(before ?? DayLog(date: day)),
    ),
  ));
}

/// Log one day: flow, pain, mood, symptoms and a private note.
class DayLogSheet extends StatefulWidget {
  const DayLogSheet(
      {super.key, required this.controller, required this.day, this.onChanged});
  final CycleController controller;
  final DateTime day;

  /// Called with the unsaved log each time she changes something.
  final ValueChanged<DayLog>? onChanged;

  @override
  State<DayLogSheet> createState() => _DayLogSheetState();
}

class _DayLogSheetState extends State<DayLogSheet> {
  late DayLog _log =
      widget.controller.logFor(widget.day) ?? DayLog(date: widget.day);
  late final _note = TextEditingController(text: _log.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  DayLog get _current => _log.copyWith(note: _note.text.trim());

  void _change(DayLog log) {
    setState(() => _log = log);
    widget.onChanged?.call(_current);
  }

  Future<void> _save() async {
    await widget.controller.saveDay(_current);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final isToday = widget.day == widget.controller.today;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(text, style: t.titleSmall),
        );

    Widget symptomChips(Iterable<Symptom> list) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in list)
              FilterChip(
                label: Text(s.label),
                selected: _log.symptoms.contains(s),
                onSelected: (on) => _change(_log.copyWith(
                    symptoms: on
                        ? {..._log.symptoms, s}
                        : ({..._log.symptoms}..remove(s)))),
              ),
          ],
        );

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                isToday
                    ? 'Today, ${shortDate(widget.day)}'
                    : shortDate(widget.day),
                style: t.titleLarge),
            heading('Flow'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in FlowLevel.values)
                ChoiceChip(
                  key: Key('flow-${f.name}'),
                  label: Text(
                      f == FlowLevel.none ? f.label : '${f.emoji} ${f.label}'),
                  selected: _log.flow == f,
                  onSelected: (_) => _change(_log.copyWith(flow: f)),
                ),
            ]),
            heading(_log.pain == null
                ? 'Pain (not logged)'
                : 'Pain: ${_log.pain}/10'),
            Row(children: [
              Expanded(
                child: Slider(
                  key: const Key('pain-slider'),
                  value: (_log.pain ?? 0).toDouble(),
                  min: 0,
                  max: 10,
                  divisions: 10,
                  label: '${_log.pain ?? 0}',
                  onChanged: (v) => _change(_log.copyWith(pain: v.round())),
                ),
              ),
              if (_log.pain != null)
                TextButton(
                  onPressed: () => _change(_log.copyWith(clearPain: true)),
                  child: const Text('Clear'),
                ),
            ]),
            heading('Mood'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in Mood.values)
                FilterChip(
                  label: Text('${m.emoji} ${m.label}'),
                  selected: _log.moods.contains(m),
                  onSelected: (on) => _change(_log.copyWith(
                      moods: on
                          ? {..._log.moods, m}
                          : ({..._log.moods}..remove(m)))),
                ),
            ]),
            heading('Body'),
            symptomChips(Symptom.values.where((s) => !s.isMidlife)),
            heading('Midlife changes'),
            symptomChips(Symptom.values.where((s) => s.isMidlife)),
            heading('Private note'),
            TextField(
              key: const Key('day-note'),
              controller: _note,
              maxLines: 3,
              maxLength: 500,
              onChanged: (_) => widget.onChanged?.call(_current),
              decoration: const InputDecoration(
                  hintText: 'Anything else? Only you can see this.'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('save-day'),
              onPressed: _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
