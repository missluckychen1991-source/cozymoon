import 'package:flutter/material.dart';

import '../app_state.dart';
import '../journal/journal_screen.dart';
import '../lock/privacy_lock_screen.dart';
import '../models/profile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = state.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Friend vibe', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final v in FriendVibe.values)
              ChoiceChip(
                label: Text('${v.emoji} ${v.label}'),
                selected: p.vibe == v,
                onSelected: (_) => state.update(p.copyWith(vibe: v)),
              ),
          ]),
          const SizedBox(height: 16),
          SwitchListTile(
            value: state.nightMode,
            onChanged: (_) => state.toggleNight(),
            title: const Text('Cozy Dark mode'),
            contentPadding: EdgeInsets.zero,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: const Text('Last period start'),
            subtitle: Text(p.lastPeriodStart == null
                ? 'Not set'
                : '${p.lastPeriodStart!.day}/${p.lastPeriodStart!.month}/${p.lastPeriodStart!.year}'),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: p.lastPeriodStart ?? now,
                firstDate: now.subtract(const Duration(days: 120)),
                lastDate: now,
              );
              if (picked != null) {
                await state.update(p.copyWith(lastPeriodStart: picked));
              }
            },
          ),
          const Divider(height: 32),
          ListenableBuilder(
            listenable: state.lock,
            builder: (context, _) => ListTile(
              key: const Key('open-privacy-lock'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_outline),
              title: const Text('Privacy lock'),
              subtitle: Text(state.lock.enabled
                  ? 'On · PIN${state.lock.useBiometrics ? ' + fingerprint or face' : ''}'
                  : 'Off · add a PIN to keep your data private'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PrivacyLockScreen(lock: state.lock))),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.local_fire_department_outlined),
            title: const Text('Journal & cozy streaks'),
            subtitle: Text(state.journal.settings.showStreaks
                ? 'Streaks on, with ${state.journal.settings.restDays} rest days built in'
                : 'Streaks off'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => JournalSettingsSheet(journal: state.journal),
            ),
          ),
          const Divider(height: 32),
          const Text(
            '🔒 Your nickname, check-ins, journal and cycle dates are stored only on this phone.\n\n'
            'CozyMoon is a wellness companion, not a medical service. It does not diagnose '
            'or treat anything. For health concerns, please talk to a doctor. In an emergency, '
            'call your local emergency number.',
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            key: const Key('erase-all'),
            onPressed: () async {
              final sure = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Erase everything?'),
                  content: const Text(
                      'This removes your cycle logs, journal, chats, check-ins '
                      'and settings from this phone, plus your private backup '
                      'if you turned it on. It can\'t be undone.\n\n'
                      'Anonymous posts you shared at the Tea Table stay there.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Keep my data'),
                    ),
                    TextButton(
                      key: const Key('erase-all-confirm'),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Erase everything'),
                    ),
                  ],
                ),
              );
              if (sure != true) return;
              await state.reset();
              if (context.mounted) {
                Navigator.of(context).popUntil((r) => r.isFirst);
              }
            },
            child: const Text('Erase my data and start over'),
          ),
        ],
      ),
    );
  }
}
