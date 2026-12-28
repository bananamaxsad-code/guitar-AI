import 'package:flutter/services.dart';

import '../../design_system/ui.dart';
import '../ai_coach/cloud.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  String? _message;
  bool _busy = false;
  bool _create = false;
  bool _useCode = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task, String failure) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await task();
    } on EmailDeliveryIssue catch (issue) {
      if (mounted) {
        setState(
          () => _message = switch (issue) {
            EmailDeliveryIssue.restricted => 'accountRestricted',
            EmailDeliveryIssue.rateLimit => 'accountRateLimit',
          },
        );
      }
    } catch (_) {
      if (mounted) setState(() => _message = failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _request(Cloud cloud) {
    final email = _sentTo ?? _email.text.trim();
    if (email.length > 254 || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      setState(() => _message = 'accountBadEmail');
      return;
    }
    _run(() async {
      await cloud.requestCode(email, create: _create);
      if (!mounted) return;
      _code.clear();
      setState(() {
        _sentTo = email;
        _useCode = false;
      });
    }, 'accountSendFailed');
  }

  void _verify(Cloud cloud) {
    final email = _sentTo;
    final code = _code.text.trim();
    if (email == null || !RegExp(r'^\d{6,10}$').hasMatch(code)) {
      setState(() => _message = 'accountBadCode');
      return;
    }
    _run(() => cloud.verifyCode(email, code), 'accountVerifyFailed');
  }

  Future<void> _erase(Cloud cloud, Progress progress) async {
    final c = context;
    final yes = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(c.t('accountDelete')),
        content: Text(c.t('accountDeleteTip')),
        actions: [
          TextButton(onPressed: () => d.pop(false), child: Text(c.t('cancel'))),
          FilledButton(onPressed: () => d.pop(true), child: Text(c.t('delete'))),
        ],
      ),
    );
    if (yes == true && mounted) {
      await _run(() => cloud.erase(progress), 'cloudEraseError');
    }
  }

  Future<void> _importGuest(Cloud cloud, Progress progress) async {
    final c = context;
    final yes = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(c.t('accountImport')),
        content: Text(c.t('accountImportTip')),
        actions: [
          TextButton(onPressed: () => d.pop(false), child: Text(c.t('cancel'))),
          FilledButton(onPressed: () => d.pop(true), child: Text(c.t('accountCopy'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _run(() async {
      final repo = PreferencesRepo();
      final guest = Progress(repo, await repo.read());
      try {
        if (!mounted || cloud.accountId == null || cloud.accountId != progress.accountId) return;
        final added = await progress.importGuest(guest);
        if (c.mounted) c.message(c.t(added > 0 ? 'accountImported' : 'accountNothingToImport'));
      } finally {
        guest.dispose();
      }
    }, 'failedSave');
  }

  @override
  Widget build(BuildContext c) {
    final cloud = CloudScope.of(c);
    final p = c.p;
    final email = cloud?.email;
    if (cloud == null) return Frame(c.t('account'), [Hint(c.t('accountUnavailable'))]);
    if (cloud.accountId != p.accountId) {
      return Frame(c.t('account'), [const Center(child: CircularProgressIndicator())]);
    }
    return Frame(c.t('account'), [
      if (email == null) ...[
        Hint(c.t('accountIntro')),
        gap,
        if (_sentTo == null) ...[
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(c.t('accountSignIn'))),
              ButtonSegment(value: true, label: Text(c.t('accountRegister'))),
            ],
            selected: {_create},
            onSelectionChanged: _busy
                ? null
                : (value) => setState(() {
                    _create = value.single;
                    _message = null;
                  }),
          ),
          gap,
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: c.t('accountEmail'),
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _request(cloud),
          ),
          gap,
          Primary(
            c.t('accountSendCode'),
            _busy ? null : () => _request(cloud),
            icon: Icons.mail_outline,
          ),
        ] else ...[
          Text('${c.t('accountCodeSent')} $_sentTo', style: style(16)),
          small,
          Hint(c.t('accountOpenLink')),
          gap,
          if (_useCode) ...[
            TextField(
              controller: _code,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: InputDecoration(
                labelText: c.t('accountCode'),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _verify(cloud),
            ),
            gap,
            Primary(
              c.t('accountVerify'),
              _busy ? null : () => _verify(cloud),
              icon: Icons.arrow_forward_rounded,
            ),
          ] else
            OutlinedButton(
              onPressed: _busy ? null : () => setState(() => _useCode = true),
              child: Text(c.t('accountUseCode')),
            ),
          Wrap(
            children: [
              TextButton(
                onPressed: _busy ? null : () => _request(cloud),
                child: Text(c.t('accountResend')),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _sentTo = null;
                        _message = null;
                        _code.clear();
                      }),
                child: Text(c.t('accountEditEmail')),
              ),
            ],
          ),
        ],
        if (cloud.linkFailed && !_busy && _message == null)
          Hint(c.t('accountLinkFailed'), color: pink),
      ] else ...[
        Sheet(
          child: Row(
            children: [
              Icon(Icons.person_outline_rounded, color: c.accent),
              space,
              Expanded(child: Text(email, style: style(16))),
            ],
          ),
        ),
        gap,
        Tile(
          Icons.sync_rounded,
          c.t('sync'),
          sub: c.t('accountSyncTip'),
          tap: _busy
              ? null
              : () => _run(() async {
                  await cloud.sync(p);
                  if (c.mounted) c.message(c.t('synced'));
                }, 'accountSyncFailed'),
        ),
        small,
        Tile(
          Icons.move_to_inbox_outlined,
          c.t('accountImport'),
          tap: _busy ? null : () => _importGuest(cloud, p),
        ),
        gap,
        SwitchListTile(
          value: p.cloud,
          title: Text(c.t('cloud')),
          subtitle: Hint(c.t('consent')),
          onChanged: _busy ? null : (enabled) => p.set('cloud', enabled),
        ),
        gap,
        Tile(
          Icons.logout_rounded,
          c.t('accountSignOut'),
          tap: _busy ? null : () => _run(cloud.signOut, 'accountSyncFailed'),
        ),
        small,
        Tile(
          Icons.delete_outline_rounded,
          c.t('accountDelete'),
          tone: pink,
          tap: _busy ? null : () => _erase(cloud, p),
        ),
      ],
      if (_busy) ...[gap, const LinearProgressIndicator()],
      if (_message case final message?) ...[gap, Hint(c.t(message), color: pink)],
    ]);
  }
}
