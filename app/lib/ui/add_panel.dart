import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'atoms.dart';
import 'edit_sheet.dart'
    show CommitButton, DueDateField, kFormGap, kGoalHint, kMarksHint;
import 'manage_subjects.dart' show Swatch;

/// The "new assignment" panel, revealed by the + button in the header.
///
/// A subject can be created inline while adding, which is the only place the
/// web app let you mint one — keeping that flow means the common case (a new
/// unit, first assignment) is one pass rather than two.
class AddPanel extends StatefulWidget {
  const AddPanel({super.key, required this.store, required this.onCreated});

  final AppStore store;

  /// Called with the new assignment so the list can expand it.
  final ValueChanged<Assignment> onCreated;

  @override
  State<AddPanel> createState() => _AddPanelState();
}

/// Sentinel value for the "+ New subject…" option in the dropdown.
const _newSubject = '__new';

class _AddPanelState extends State<AddPanel> {
  final _title = TextEditingController();
  final _subjectName = TextEditingController();
  final _outOf = TextEditingController();
  final _goal = TextEditingController();
  final _titleFocus = FocusNode();
  final _subjectFocus = FocusNode();

  String _subjectId = '';
  String _due = '';

  /// What the assignment is marked out of, when it is known at the time it is
  /// added — which it usually is, since the spec says so. The score itself
  /// arrives weeks later, from the card's EDIT sheet.
  double? _outOfValue;

  /// The score being aimed for, when it is known up front — which it often is
  /// for anything that has to be passed in its own right.
  double? _goalValue;
  late String _picked = widget.store.nextColor;

  @override
  void initState() {
    super.initState();
    _titleFocus.requestFocus();
  }

  @override
  void dispose() {
    _title.dispose();
    _subjectName.dispose();
    _outOf.dispose();
    _goal.dispose();
    _titleFocus.dispose();
    _subjectFocus.dispose();
    super.dispose();
  }

  void _create() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _titleFocus.requestFocus();
      return;
    }

    var subjectId = _subjectId.isEmpty ? null : _subjectId;
    if (_subjectId == _newSubject) {
      final name = _subjectName.text.trim();
      if (name.isEmpty) {
        _subjectFocus.requestFocus();
        return;
      }
      subjectId = widget.store.addSubject(name, _picked).id;
    }

    final created = widget.store.addAssignment(
      title: title,
      subjectId: subjectId,
      due: _due,
      outOf: _outOfValue,
    );
    if (_goalValue != null) widget.store.setGoal(created, _goalValue);

    setState(() {
      _title.clear();
      _subjectName.clear();
      _outOf.clear();
      _outOfValue = null;
      _goal.clear();
      _goalValue = null;
      _due = '';
      _subjectId = subjectId ?? '';
      _picked = widget.store.nextColor;
    });
    widget.onCreated(created);
  }

  @override
  Widget build(BuildContext context) {
    final creatingSubject = _subjectId == _newSubject;
    // What [_create] would refuse, said before the tap rather than after.
    final reason = _title.text.trim().isEmpty
        ? 'Needs a title'
        : creatingSubject && _subjectName.text.trim().isEmpty
        ? 'Needs a subject name'
        : null;

    return Surface(
      topBorder: C.mark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('New assignment'),
          const SizedBox(height: kFormGap),
          LabelledField(
            label: 'Assignment',
            child: TextField(
              controller: _title,
              focusNode: _titleFocus,
              style: T.input,
              textInputAction: TextInputAction.done,
              decoration: fieldDecoration(hint: 'e.g. Comparative essay'),
              // Rebuilt as it is typed, so Track it greys and ungreys.
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _create(),
            ),
          ),
          const SizedBox(height: kFormGap),
          LayoutBuilder(
            builder: (context, constraints) {
              final subject = LabelledField(
                label: 'Subject',
                child: SubjectDropdown<String>(
                  value: _subjectId,
                  semanticLabel: 'Subject',
                  onChanged: (v) {
                    setState(() => _subjectId = v ?? '');
                    if (v == _newSubject) _subjectFocus.requestFocus();
                  },
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Unfiled')),
                    for (final s in widget.store.subjects)
                      DropdownMenuItem(value: s.id, child: Text(s.name)),
                    const DropdownMenuItem(
                      value: _newSubject,
                      child: Text('+ New subject…'),
                    ),
                  ],
                ),
              );
              final date = DueDateField(
                value: _due,
                onChanged: (v) => setState(() => _due = v),
              );
              final marks = LabelledField(
                label: 'Marks',
                child: NumberField(
                  controller: _outOf,
                  hint: kMarksHint,
                  semanticLabel: 'Marks the assignment is out of',
                  onChanged: (v) => setState(() => _outOfValue = v),
                ),
              );
              final goal = LabelledField(
                label: 'Goal',
                child: NumberField(
                  controller: _goal,
                  hint: kGoalHint,
                  semanticLabel: 'Goal score',
                  onChanged: (v) => setState(() => _goalValue = v),
                ),
              );
              // Narrow phones cannot fit a dropdown and a date side by side
              // without truncating subject names, so stack below ~360px.
              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: kFormGap,
                  children: [subject, date, marks, goal],
                );
              }
              // The edit sheet's row: the date a box and a half, every number
              // box one width and the shared field height, each with a hint
              // so an empty box still says what goes in it.
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: kFormGap,
                children: [
                  subject,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 8,
                    children: [
                      Expanded(flex: 3, child: date),
                      Expanded(flex: 2, child: marks),
                      Expanded(flex: 2, child: goal),
                    ],
                  ),
                ],
              );
            },
          ),
          if (creatingSubject) ...[
            const SizedBox(height: kFormGap),
            LabelledField(
              label: 'Name the subject',
              child: TextField(
                controller: _subjectName,
                focusNode: _subjectFocus,
                style: T.input,
                textInputAction: TextInputAction.done,
                decoration: fieldDecoration(hint: 'e.g. Organic Chemistry'),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _create(),
              ),
            ),
            const SizedBox(height: kFormGap),
            LabelledField(
              label: 'Colour',
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in kPalette)
                    Tap(
                      onTap: () => setState(() => _picked = c),
                      semanticLabel: 'Use this colour',
                      child: Swatch(colour: hexToColor(c), on: c == _picked),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          // The edit sheet's commit look: greyed with its reason while the
          // form is not ready. A tap still goes to [_create], which puts the
          // cursor where the missing piece goes.
          if (reason != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(reason.toUpperCase(), style: T.eyebrow(C.ink)),
            ),
          CommitButton(
            label: 'Track it',
            ready: reason == null,
            expand: true,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}
