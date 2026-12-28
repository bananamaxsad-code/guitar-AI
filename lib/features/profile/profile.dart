import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../design_system/ui.dart';
import '../learning/course.dart';
import '../ai_coach/cloud.dart';
import '../home/home.dart';
import '../rhythm_detection/rhythm.dart';

class Profile extends StatelessWidget {
  const Profile({super.key});
  Future<void> erase(BuildContext c) async {
    final p = c.p;
    final yes = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(c.t('confirm')),
        actions: [
          TextButton(onPressed: () => d.pop(false), child: Text(c.t('cancel'))),
          FilledButton(onPressed: () => d.pop(true), child: Text(c.t('delete'))),
        ],
      ),
    );
    if (yes == true) {
      await p.reset();
      if (c.mounted) c.go('/intro');
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = c.p, week = p.week;
    final latest = p.history.where(
      (s) => s.finished && course.find(s.lesson).kind == Exercise.rhythm,
    );
    final peak = week.reduce((a, b) => a > b ? a : b);
    final date = DateTime.now();
    return Frame(c.t('profile'), [
      if (Cloud.configured) ...[
        Tile(
          Icons.person_outline_rounded,
          c.t('account'),
          sub: p.accountId == CloudScope.of(c)?.accountId
              ? CloudScope.of(c)?.email ?? c.t('guestProfile')
              : c.t('guestProfile'),
          tap: () => c.open('account'),
        ),
        gap,
      ],
      Sheet(
        child: Column(
          children: [
            Wrap(
              spacing: 18,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final item in [
                  ('sessions', '${p.history.length}'),
                  ('chords', '${p.learned.length}'),
                  ('time', duration(p.seconds)),
                  ('streak', '${p.streak}'),
                ])
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(item.$2, style: style(21, color: c.accent)),
                      Hint(c.t(item.$1)),
                    ],
                  ),
              ],
            ),
            gap,
            Text('${c.t('todayGoal')}   ${p.today ~/ 60} / ${p.goal} ${c.t('min')}'),
            small,
            Meter(p.today / (60 * p.goal)),
            if (latest.isNotEmpty) ...[
              small,
              Hint(
                '${c.t('rhythm')} · ${latest.map((s) => s.bpm).reduce((a, b) => a > b ? a : b)} BPM',
              ),
            ],
          ],
        ),
      ),
      Section(c.t('weekly')),
      Sheet(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (int i = 0; i < 7; i++)
              Expanded(
                child: Column(
                  children: [
                    FittedBox(
                      child: Text(duration(week[i]), style: style(11, color: c.dim)),
                    ),
                    small,
                    AnimatedContainer(
                      duration: c.motion,
                      width: 19,
                      height: 5 + (peak == 0 ? 0 : week[i] * 72 / peak),
                      decoration: BoxDecoration(
                        color: week[i] == 0 ? c.layer : c.accent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    small,
                    Text(
                      DateFormat.E(p.english ? 'en' : 'ru')
                          .format(date.subtract(Duration(days: 6 - i))),
                      style: style(12),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      Section(c.t('mastery')),
      if (Cloud.configured) ...[
        Tile(
          Icons.person_outline_rounded,
          c.t('account'),
          sub: p.accountId == CloudScope.of(c)?.accountId
              ? CloudScope.of(c)?.email ?? c.t('guestProfile')
              : c.t('guestProfile'),
          tap: () => c.open('account'),
        ),
        gap,
      ],
      Sheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final k in [
              Exercise.notes,
              Exercise.chord,
              Exercise.switcher,
              Exercise.rhythm,
            ]) ...[
              Row(
                children: [
                  Expanded(child: Text(c.t(k.name), style: style(15))),
                  Text(percent(p.mastery(k)), style: style(15, color: c.accent)),
                ],
              ),
              small,
              Meter(p.mastery(k) ?? 0),
              gap,
            ],
            Hint(c.t('emptyStats')),
          ],
        ),
      ),
      Section(c.t('history')),
      if (p.history.isEmpty) Hint(c.t('noHistory')),
      for (final s in p.history) ...[Recent(s), small],
      Section(c.t('settings')),
      Tile(
        Icons.tune_rounded,
        c.t('custom'),
        sub: '${c.t('guitar${p.prefs['guitar'] ?? 0}')} · ${c.t('lvl${p.level}')}',
        tap: () => c.open('intro'),
      ),
      small,
      Sheet(
        pad: 5,
        child: Column(
          children: [
            for (final x in [
              ('left', p.left),
              ('voice', p.voice),
              ('camera', p.camera),
              ('front', p.front),
              ('light', p.light),
            ])
              SwitchListTile(value: x.$2, title: Text(c.t(x.$1)), onChanged: (v) => p.set(x.$1, v)),
            ListTile(
              title: Text(c.t('lang')),
              trailing: DropdownButton<bool>(
                value: p.english,
                items: const [
                  DropdownMenuItem(value: false, child: Text('Русский')),
                  DropdownMenuItem(value: true, child: Text('English')),
                ],
                onChanged: (v) => p.set('english', v),
              ),
            ),
            ListTile(
              title: Text(c.t('latency')),
              subtitle: Hint(c.t('latencyTip')),
              trailing: Text('${p.latency} ${c.t('ms')}'),
            ),
            Slider(
              min: -100,
              max: 400,
              divisions: 50,
              value: p.latency.toDouble(),
              onChanged: (v) => p.set('latency', v.round()),
            ),
          ],
        ),
      ),
      Section(c.t('privacy')),
      Hint(c.t('privacyTip')),
      gap,
      Tile(
        Icons.copy_all_outlined,
        c.t('export'),
        tap: () async {
          await Clipboard.setData(ClipboardData(text: jsonEncode(p.export())));
          if (c.mounted) c.message(c.t('copied'));
        },
      ),
      small,
      if (p.accountId == null)
        Tile(Icons.delete_outline_rounded, c.t('wipe'), tone: pink, tap: () => erase(c)),
    ], tab: true);
  }
}

class Results extends StatelessWidget {
  final String id;
  const Results(this.id, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = c.p;
    final s = p.history.where((s) => s.id == id).firstOrNull;
    if (s == null) return Frame(c.t('result'), [Hint(c.t('noHistory'))]);
    final lesson = course.find(s.lesson);
    final next = p.recommended;
    final spread = BeatGrid.deviation(s.errors);
    return Frame(c.t('result'), [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: .65, end: 1),
        duration: c.motion,
        builder: (_, v, _) => Transform.scale(
          scale: v,
          child: Icon(
            s.finished ? Icons.check_circle_rounded : Icons.history_rounded,
            size: 68,
            color: c.accent,
          ),
        ),
      ),
      gap,
      Text(
        s.finished ? c.t('passed') : c.t('result'),
        style: style(26),
        textAlign: TextAlign.center,
      ),
      small,
      Center(child: Hint(c.titleOf(lesson))),
      gap,
      if (Cloud.configured) ...[
        Tile(
          Icons.person_outline_rounded,
          c.t('account'),
          sub: p.accountId == CloudScope.of(c)?.accountId
              ? CloudScope.of(c)?.email ?? c.t('guestProfile')
              : c.t('guestProfile'),
          tap: () => c.open('account'),
        ),
        gap,
      ],
      Sheet(
        child: Column(
          children: [
            for (final a in [
              ('time', duration(s.seconds)),
              if (s.attempts > 0) ...[
                ('accuracy', percent(s.ratio)),
                ('hits', '${s.hits} / ${s.attempts}'),
              ],
              if (s.errors.isNotEmpty) ('tempo', '${s.bpm} BPM'),
              if (spread != null) ('rhythm', 'σ ${spread.round()} ${c.t('ms')}'),
              if (s.changes.isNotEmpty) ('switcher', '${s.changes.last} ${c.t('ms')}'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text(c.t(a.$1), style: style(16))),
                    Text(a.$2, style: style(20, color: c.accent)),
                  ],
                ),
              ),
            if (s.ratio != null) ...[small, Meter(s.ratio!)],
          ],
        ),
      ),
      if (s.misses.isNotEmpty) ...[
        Section(c.t('missed')),
        Hint(s.misses.toSet().map((m) => '${c.t('string')} $m').join('   /   ')),
      ],
      if (s.errors.isNotEmpty) ...[
        Section(c.t('rhythm')),
        Wrap(
          spacing: 6,
          children: [
            for (final v in s.errors) Chip(label: Text('${v > 0 ? '+' : ''}$v ${c.t('ms')}')),
          ],
        ),
      ],
      if (p.saveError) Hint(c.t('failedSave'), color: pink),
      Section(c.t('recommend')),
      Tile(Icons.school_outlined, c.titleOf(next), tap: () => c.open('lesson/${next.id}')),
      gap,
      Primary(c.t('repeat'), () => c.replace('/live/${lesson.id}'), icon: Icons.replay_rounded),
      small,
      TextButton(onPressed: () => c.go('/home'), child: Text(c.t('leftHome'))),
    ]);
  }
}
