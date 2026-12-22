import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../cycle/cycle_models.dart';
import '../cycle/cycle_store.dart';
import '../cycle/export.dart';
import '../cycle/screenings.dart';
import 'cycle_screen.dart' show shortDate;
import 'visit_summary_sheet.dart';

/// Life stage, reminders, checkups, backup, export and delete.
class CycleSettingsScreen extends StatelessWidget {
  const CycleSettingsScreen({super.key, required this.controller});
  final CycleController controller;

  Future<void> _set(CycleSettings s) => controller.updateSettings(s);

  Future<void> _setReminders(BuildContext context, CycleSettings s,
      {bool askPermission = false}) async {
    await _set(s);
    if (!askPermission) return;
    final allowed = await controller.askForNotifications();
    if (!allowed && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(remindersBlockedText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final r = s.reminders;
        final t = Theme.of(context).textTheme;
        Widget heading(String text) => Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 4),
              child: Text(text, style: t.titleMedium),
            );

        return Scaffold(
          appBar: AppBar(title: const Text('Cycle settings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              heading('Where I am in life'),
              const Text(
                  'This helps me read changes kindly. Wider forecast windows in '
                  'perimenopause, and no fertile window after menopause.'),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final l in LifeStage.values)
                  ChoiceChip(
                    key: Key('stage-${l.name}'),
                    label: Text(l.label),
                    selected: s.lifeStage == l,
                    onSelected: (_) => _set(s.copyWith(lifeStage: l)),
                  ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show fertile window estimate'),
                subtitle: const Text('A rough guess, never birth control'),
                value: s.showFertile,
                onChanged: (v) => _set(s.copyWith(showFertile: v)),
              ),
              heading('Gentle reminders'),
              SwitchListTile(
                key: const Key('remind-period'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Period coming soon'),
                subtitle: Text(
                    '${r.periodSoonDaysBefore} ${r.periodSoonDaysBefore == 1 ? 'day' : 'days'} '
                    'before the earliest expected day, at 9 am'),
                value: r.periodSoon,
                onChanged: (v) => _setReminders(
                    context, s.copyWith(reminders: r.copyWith(periodSoon: v)),
                    askPermission: v),
              ),
              if (r.periodSoon)
                Wrap(spacing: 8, children: [
                  for (final d in const [1, 2, 3, 5])
                    ChoiceChip(
                      label: Text('$d ${d == 1 ? 'day' : 'days'} before'),
                      selected: r.periodSoonDaysBefore == d,
                      onSelected: (_) => _set(s.copyWith(
                          reminders: r.copyWith(periodSoonDaysBefore: d))),
                    ),
                ]),
              SwitchListTile(
                key: const Key('remind-log'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Log today'),
                subtitle: Text('Every day at '
                    '${TimeOfDay(hour: r.logHour, minute: r.logMinute).format(context)}'),
                value: r.logToday,
                onChanged: (v) => _setReminders(
                    context, s.copyWith(reminders: r.copyWith(logToday: v)),
                    askPermission: v),
              ),
              if (r.logToday)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime:
                            TimeOfDay(hour: r.logHour, minute: r.logMinute),
                      );
                      if (picked != null) {
                        await _set(s.copyWith(
                            reminders: r.copyWith(
                                logHour: picked.hour,
                                logMinute: picked.minute)));
                      }
                    },
                    icon: const Icon(Icons.schedule),
                    label: const Text('Change time'),
                  ),
                ),
              SwitchListTile(
                key: const Key('remind-screenings'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Checkups and screenings'),
                subtitle: const Text('A week before, and on the day'),
                value: r.screenings,
                onChanged: (v) => _setReminders(
                    context, s.copyWith(reminders: r.copyWith(screenings: v)),
                    askPermission: v),
              ),
              if (r.screenings)
                ListTile(
                  key: const Key('open-screenings'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Text('🩺', style: TextStyle(fontSize: 22)),
                  title: const Text('Choose checkups and dates'),
                  subtitle: Text(() {
                    final on =
                        s.screenings.where((x) => x.enabled && x.due != null);
                    return on.isEmpty ? 'None set yet' : '${on.length} set';
                  }()),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          ScreeningsScreen(controller: controller))),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Discreet wording'),
                subtitle: const Text(
                    'Notifications never say "period", in case someone sees your screen'),
                value: r.discreet,
                onChanged: (v) =>
                    _set(s.copyWith(reminders: r.copyWith(discreet: v))),
              ),
              heading('Privacy'),
              const Text(
                  '🔒 Your cycle logs live on this phone. Nothing is ever shared '
                  'or sold, and nothing is used for ads.'),
              SwitchListTile(
                key: const Key('cloud-backup'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Private cloud backup'),
                subtitle: Text(controller.cloud.available
                    ? 'Keeps a copy only your anonymous account can read, so '
                        'logs survive a lost phone'
                    : 'Available once the app is connected to its cloud'),
                value: s.cloudBackup,
                onChanged: !controller.cloud.available
                    ? null
                    : (v) => v
                        ? _set(s.copyWith(cloudBackup: true))
                        : controller.stopBackupAndDeleteCloud(),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('export'),
                onPressed: () => _export(context),
                icon: const Icon(Icons.ios_share),
                label: const Text('Export my data or a doctor summary'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('erase-cycle'),
                onPressed: () => _confirmErase(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete all my cycle data'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _export(BuildContext context) async {
    final screen = context;
    final summary = visitSummaryFor(controller).toText();
    final csv = logsToCsv(controller.logs.values);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Take your data with you',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
              'Copy it, or open your email app to send it to yourself or '
              'your doctor. Nothing is sent unless you send it.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('copy-summary'),
            onPressed: () => _copy(context, summary, 'Doctor summary copied'),
            icon: const Icon(Icons.medical_information_outlined),
            label: const Text('Copy doctor summary'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('export-visit-pdf'),
            onPressed: () {
              Navigator.of(context).pop();
              showVisitSummarySheet(screen, controller);
            },
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Doctor summary as PDF'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _copy(context, csv, 'All logs copied as CSV'),
            icon: const Icon(Icons.table_chart_outlined),
            label: const Text('Copy all logs (CSV)'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri(
              scheme: 'mailto',
              queryParameters: {
                'subject': 'My CozyMoon cycle data',
                'body': '$summary\n\nAll logs (CSV):\n$csv',
              },
            )),
            icon: const Icon(Icons.email_outlined),
            label: const Text('Email it'),
          ),
        ]),
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _confirmErase(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all cycle data?'),
        content: const Text(
            'This removes every logged day, your reminders and any cloud '
            'backup. It cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep it')),
          TextButton(
              key: const Key('confirm-erase'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (yes == true) {
      await controller.eraseAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('All cycle data deleted.')));
      }
    }
  }
}

/// Pick which checkups to be reminded about, and when they are due.
class ScreeningsScreen extends StatelessWidget {
  const ScreeningsScreen({super.key, required this.controller});
  final CycleController controller;

  Future<void> _update(Screening updated) async {
    final s = controller.settings;
    await controller.updateSettings(s.copyWith(screenings: [
      for (final x in s.screenings) x.id == updated.id ? updated : x,
    ]));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final t = Theme.of(context).textTheme;
        return Scaffold(
          appBar: AppBar(title: const Text('Checkups & screenings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(
                    'Turn on the ones that fit you and set when each is next '
                    'due. The suggested gaps are common guidelines; your '
                    'doctor\'s advice comes first.'),
              ),
              for (final s in controller.settings.screenings) ...[
                Card(
                  key: Key('screening-${s.id}'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${s.emoji} ${s.name}',
                                style: t.titleSmall),
                            value: s.enabled,
                            onChanged: (v) async {
                              var next = s.copyWith(enabled: v);
                              if (v && s.due == null) {
                                final picked = await _pickDue(context, s);
                                if (picked == null) return;
                                next = next.copyWith(due: picked);
                              }
                              await _update(next);
                              if (v) {
                                await controller.askForNotifications();
                              }
                            },
                          ),
                          Text(s.hint, style: t.bodySmall),
                          const SizedBox(height: 8),
                          Wrap(spacing: 8, runSpacing: 4, children: [
                            ActionChip(
                              avatar: const Icon(Icons.event, size: 18),
                              label: Text(s.due == null
                                  ? 'Set due date'
                                  : 'Due ${shortDate(s.due!)} ${s.due!.year}'),
                              onPressed: () async {
                                final picked = await _pickDue(context, s);
                                if (picked != null) {
                                  await _update(
                                      s.copyWith(due: picked, enabled: true));
                                }
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.check, size: 18),
                              label: const Text('Done today'),
                              onPressed: () =>
                                  _update(s.markDone(controller.today)),
                            ),
                            PopupMenuButton<int>(
                              tooltip: 'How often',
                              onSelected: (m) =>
                                  _update(s.copyWith(intervalMonths: m)),
                              itemBuilder: (_) => [
                                for (final m in const [6, 12, 24, 36, 60, 120])
                                  PopupMenuItem(
                                      value: m, child: Text(_every(m))),
                              ],
                              child: Chip(
                                avatar: const Icon(Icons.repeat, size: 18),
                                label: Text(_every(s.intervalMonths)),
                              ),
                            ),
                          ]),
                        ]),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _every(int months) => months % 12 == 0
      ? (months == 12 ? 'Every year' : 'Every ${months ~/ 12} years')
      : 'Every $months months';

  Future<DateTime?> _pickDue(BuildContext context, Screening s) {
    final today = controller.today;
    return showDatePicker(
      context: context,
      helpText: 'When is your next ${s.name.toLowerCase()} due?',
      initialDate: s.due ?? DateTime(today.year, today.month + 1, today.day),
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 11),
    );
  }
}
