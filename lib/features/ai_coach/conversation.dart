import 'package:flutter_tts/flutter_tts.dart';

import '../../design_system/ui.dart';
import '../../core/music.dart';

import '../chord_library/diagram.dart';
import 'cloud.dart';
import 'commands.dart';

class Conversation extends StatefulWidget {
  const Conversation({super.key});
  @override
  State<Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<Conversation> with WidgetsBindingObserver {
  final input = TextEditingController();
  String? answer, question;
  FlutterTts? tts;
  bool busy = false, spoken = false, dictating = false, fallback = false;
  Chord? selected;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SpeechInput.available().then((v) {
      if (mounted) setState(() => spoken = v);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      tts?.stop();
      if (dictating) SpeechInput.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    tts?.stop();
    SpeechInput.cancel();
    super.dispose();
  }

  String local(BuildContext c, String text) {
    final q = text.toLowerCase();
    final chord = chords
        .where((a) => q.split(RegExp(r'[\s?.,!]+')).contains(a.name.toLowerCase()))
        .firstOrNull;
    if (chord != null) {
      selected = chord;
      return '${chord.name} · ${chord.notes}\n${c.t('chordBody')}';
    }
    if (RegExp('строй|настро|тюнер|tun').hasMatch(q)) return c.t('setupBody');
    if (RegExp('ритм|темп|rhythm|beat|tempo').hasMatch(q)) return c.t('pulseBody');
    if (RegExp('повтор|review|ошиб|wrong|урок|lesson').hasMatch(q)) {
      final l = c.p.review;
      return '${c.titleOf(l)}. ${c.bodyOf(l)}';
    }
    if (RegExp('пальц|finger|перебор').hasMatch(q)) return c.t('arpeggioBody');
    return c.t('answerDefault');
  }

  Future<void> dictate() async {
    await tts?.stop();
    if (!mounted) return;
    setState(() => dictating = true);
    final text = await SpeechInput.listen(context.p.english);
    if (!mounted) return;
    setState(() => dictating = false);
    if (text != null) {
      input.text = text;
    } else {
      context.message(context.t('offlineSpeech'));
    }
  }

  Future<void> ask(String words) async {
    if (busy || dictating || words.trim().isEmpty) return;
    final p = context.p;
    setState(() {
      busy = true;
      fallback = false;
      selected = null;
      question = words.trim();
      answer = null;
    });
    input.clear();
    FocusScope.of(context).unfocus();
    String? reply;
    final cloud = CloudScope.of(context);
    if (cloud != null && p.cloud && p.accountId != null && p.accountId == cloud.accountId) {
      try {
        reply = await cloud.ask(question!, p);
      } catch (_) {
        fallback = true;
      }
    }
    if (!mounted) return;
    reply ??= local(context, question!);
    setState(() {
      answer = reply;
      busy = false;
    });
    if (p.voice && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      try {
        final voice = tts ??= FlutterTts();
        await voice.stop();
        await voice.setLanguage(p.english ? 'en-US' : 'ru-RU');
        if (mounted) await voice.speak(reply);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext c) => Frame(
    c.t('talk'),
    [
      Row(
        children: [
          const PickLogo(),
          space,
          Expanded(
            child: Text(
              c.t(
                c.p.cloud && c.p.accountId != null && c.p.accountId == CloudScope.of(c)?.accountId
                    ? 'cloud'
                    : 'offline',
              ),
              style: style(18),
            ),
          ),
        ],
      ),
      gap,
      Hint(
        c.t(
          c.p.cloud && c.p.accountId == CloudScope.of(c)?.accountId && c.p.accountId != null
              ? 'consent'
              : 'localAdvice',
        ),
      ),
      if (Cloud.configured && !c.p.cloud) ...[
        small,
        TextButton(onPressed: () => c.open('account'), child: Text(c.t('account'))),
      ],
      gap,
      Wrap(
        spacing: 7,
        children: [
          for (final v in ['Am', c.t('tuner'), c.t('rhythm'), c.t('askLast')])
            ActionChip(label: Text(v), onPressed: busy ? null : () => ask(v)),
        ],
      ),
      gap,
      TextField(
        controller: input,
        maxLength: 500,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(hintText: c.t('question'), border: const OutlineInputBorder()),
        onSubmitted: ask,
      ),
      small,
      Row(
        children: [
          if (spoken)
            IconButton(
              icon: Icon(dictating ? Icons.hearing : Icons.mic_none),
              tooltip: c.t('dictate'),
              onPressed: dictating || busy ? null : dictate,
            ),
          Expanded(
            child: Primary(
              c.t(
                dictating
                    ? 'listening'
                    : busy
                    ? 'loading'
                    : 'send',
              ),
              busy || dictating ? null : () => ask(input.text),
              icon: Icons.arrow_upward_rounded,
            ),
          ),
        ],
      ),
      if (fallback) ...[gap, Hint(c.t('network'))],
      if (question != null) ...[
        Section(question!),
        if (answer != null)
          Sheet(
            child: Column(
              children: [
                Text(answer!, style: style(16, weight: FontWeight.w500).copyWith(height: 1.55)),
                if (selected != null) ...[
                  gap,
                  Diagram(selected!),
                  gap,
                  Primary(c.t('practice'), () {
                    tts?.stop();
                    c.open('live/shape-${selected!.id}');
                  }),
                ],
              ],
            ),
          ),
      ],
      if (spoken) ...[gap, Hint(c.t('speechCaption'))],
    ],
    actions: [
      IconButton(
        onPressed: () {
          tts?.stop();
          c.p.set('voice', !c.p.voice);
        },
        tooltip: c.t('voice'),
        icon: Icon(c.p.voice ? Icons.volume_up_outlined : Icons.volume_off_outlined),
      ),
    ],
  );
}
