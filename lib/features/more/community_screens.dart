import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/domain/rafiq_intents.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';

/// Screen 33.
class AskScreen extends ConsumerWidget {
  const AskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final external = ref.read(externalServiceProvider);
    return AppScreen(
      title: context.l.askTitle,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(context.l.iftaName),
              Muted(context.l.iftaNumbers, size: 10),
              SizedBox(height: 5.u),
              Row(
                children: [
                  Expanded(
                    child: AppButton(context.l.call107, icon: Ic.phone, onTap: () => external.call('107')),
                  ),
                  SizedBox(width: 5.u),
                  Expanded(
                    child: AppButton(
                      context.l.officialSite,
                      tone: ButtonTone.outline,
                      onTap: () => external.open('https://www.dar-alifta.org'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppButton(context.l.reviewedAnswers, tone: ButtonTone.soft, onTap: () => context.push('/ask/bank')),
        AppButton(context.l.sendToSheikh, tone: ButtonTone.soft, onTap: () => context.push('/ask/sheikh')),
        AppButton(context.l.myQuestions, tone: ButtonTone.text, onTap: () => context.push('/ask/mine')),
        InfoCard(color: context.tone.amberLight, child: Body(context.l.notFatwaNote, size: 9.8)),
      ],
    );
  }
}

/// Questions leave without identity, and only after explicit consent.
class AskSheikhScreen extends ConsumerStatefulWidget {
  const AskSheikhScreen({super.key});

  @override
  ConsumerState<AskSheikhScreen> createState() => _AskSheikhScreenState();
}

class _AskSheikhScreenState extends ConsumerState<AskSheikhScreen> {
  final _text = TextEditingController();
  int _topic = 0;
  bool _consent = false;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(List<String> topics) async {
    final account = ref.read(accountServiceProvider);
    if (account.status != AccountStatus.signedIn) {
      showNote(context, context.l.needAccount);
      return;
    }
    setState(() => _busy = true);
    try {
      await account.callFunction('ask-sheikh', {
        'topic': topics[_topic],
        'text': scrubPersonalData(_text.text.trim()),
      });
      if (mounted) {
        showNote(context, context.l.questionSent);
        context.pushReplacement('/ask/mine');
      }
    } catch (_) {
      if (mounted) showNote(context, context.l.serviceClosed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topics = [
      context.l.tPrayer,
      context.l.tFast,
      context.l.tZakat,
      context.l.tFamily,
      context.l.tDealings,
      context.l.tOther,
    ];
    final ready = _consent && _text.text.trim().length >= 10;
    return AppScreen(
      title: context.l.sendToSheikhTitle,
      rafiq: false,
      footer: AppButton(context.l.sendQuestion, busy: _busy, onTap: ready ? () => _send(topics) : null),
      children: [
        SectionLabel(context.l.questionTopic),
        Wrap(
          spacing: 5.u,
          runSpacing: 5.u,
          children: [
            for (final (i, t) in topics.indexed)
              Pill(t, size: 10, selected: i == _topic, onTap: () => setState(() => _topic = i)),
          ],
        ),
        SectionLabel(context.l.yourQuestion),
        TextField(
          controller: _text,
          maxLines: 4,
          maxLength: 800,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: context.l.questionHint),
        ),
        Muted(context.l.sheikhPrivacy),
        OptionTile(
          context.l.sheikhConsent,
          multi: true,
          selected: _consent,
          onTap: () => setState(() => _consent = !_consent),
        ),
        Muted(context.l.replyTime, center: true),
      ],
    );
  }
}

/// Row level security limits this list to the asker's own questions.
class MyQuestionsScreen extends ConsumerWidget {
  const MyQuestionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScreen(
      title: context.l.myQuestions,
      children: [
        FutureBuilder(
          future: ref.read(accountServiceProvider).select('questions', order: 'created_at'),
          builder: (context, snap) {
            final rows = snap.data ?? const [];
            if (rows.isEmpty) return EmptyNote(context.l.noQuestions, icon: Ic.messageCircle);
            return Column(
              children: [
                for (final q in rows)
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.u),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(child: Muted(q['topic'] as String? ?? '')),
                              SizedBox(width: 6.u),
                              Flexible(
                                child: Pill(
                                  q['answer'] == null ? context.l.underReview : context.l.answered,
                                  selected: q['answer'] != null,
                                ),
                              ),
                            ],
                          ),
                          Body(q['text'] as String? ?? '', size: 10),
                          if (q['answer'] != null) ...[
                            SizedBox(height: 4.u),
                            InfoCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Heading(context.l.sheikhLicensed, size: 9.6),
                                  Body(q['answer'] as String, size: 10),
                                ],
                              ),
                            ),
                            Muted(context.l.answerScope),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class QuestionBankScreen extends ConsumerStatefulWidget {
  const QuestionBankScreen({this.topic, super.key});

  final String? topic;

  @override
  ConsumerState<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends ConsumerState<QuestionBankScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.questionBank,
      children: [
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: context.l.searchQuestions),
        ),
        FutureBuilder(
          future: ref
              .read(accountServiceProvider)
              .select(
                'published_answers',
                where: {if (widget.topic != null) 'topic': widget.topic},
                limit: 80,
              ),
          builder: (context, snap) {
            final q = _search.text.trim();
            final rows =
                (snap.data ?? const [])
                    .where((r) => q.isEmpty || (r['question'] as String).contains(q))
                    .toList();
            if (rows.isEmpty) return EmptyNote(context.l.bankEmpty, icon: Ic.library);
            return Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.u),
                    child: AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Heading(r['question'] as String),
                          Body(r['answer'] as String, size: 10),
                          Muted(r['source'] as String? ?? ''),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        Muted(context.l.bankRule, center: true),
        AppButton(context.l.sendToSheikh, tone: ButtonTone.soft, onTap: () => context.push('/ask/sheikh')),
      ],
    );
  }
}

class YouthScreen extends StatelessWidget {
  const YouthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final questions = [context.l.y1, context.l.y2, context.l.y3, context.l.y4];
    return AppScreen(
      title: context.l.youthQuestions,
      children: [
        Heading(context.l.youthIntro, size: 12),
        for (final q in questions)
          AppCard(onTap: () => context.push('/ask/sheikh'), child: Heading(q, size: 10.5)),
        Muted(context.l.youthNote),
        AppButton(context.l.sendYourQuestion, onTap: () => context.push('/ask/sheikh')),
        AppButton(context.l.youthSupport, tone: ButtonTone.text, onTap: () => context.push('/support')),
      ],
    );
  }
}

/// Requests are moderated on the server before anyone sees them.
class PrayForMeScreen extends ConsumerStatefulWidget {
  const PrayForMeScreen({super.key});

  @override
  ConsumerState<PrayForMeScreen> createState() => _PrayForMeScreenState();
}

class _PrayForMeScreenState extends ConsumerState<PrayForMeScreen> {
  final Set<String> _prayed = {};

  Future<void> _request() async {
    final controller = TextEditingController();
    final text = await showAppSheet<String>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Heading(context.l.anonRequest),
          SizedBox(height: 6.u),
          TextField(
            controller: controller,
            maxLines: 2,
            maxLength: 120,
            decoration: InputDecoration(hintText: context.l.anonRequestHint),
          ),
          AppButton(context.l.sendForReview, onTap: () => Navigator.pop(context, controller.text.trim())),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.isEmpty) return;
    await ref.read(accountServiceProvider).callFunction('submit-content', {
      'kind': 'dua_request',
      'body': scrubPersonalData(text),
    });
    if (mounted) showNote(context, context.l.sentForReview);
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.pleaseMakeDua,
      footer: AppButton(context.l.anonRequest, tone: ButtonTone.soft, onTap: _request),
      children: [
        const HadithCard('ghayb', size: 11.5),
        FutureBuilder(
          future: ref.read(accountServiceProvider).select('dua_requests', where: {'status': 'approved'}),
          builder: (context, snap) {
            final rows = snap.data ?? const [];
            if (rows.isEmpty) return EmptyNote(context.l.duaRequestsEmpty, icon: Ic.heartHandshake);
            return Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.u),
                    child: AppCard(
                      child: Row(
                        children: [
                          Expanded(child: Body(r['body'] as String, size: 10)),
                          Pill(
                            _prayed.contains(r['id']) ? context.l.prayedForIt : context.l.prayForIt,
                            selected: _prayed.contains(r['id']),
                            onTap: () async {
                              if (!_prayed.add(r['id'] as String)) return;
                              setState(() {});
                              await ref.read(accountServiceProvider).callFunction('dua-amen', {
                                'id': r['id'],
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        Muted(context.l.duaRequestRule, center: true),
      ],
    );
  }
}

/// Screen 36.
class AddInfoScreen extends ConsumerStatefulWidget {
  const AddInfoScreen({super.key});

  @override
  ConsumerState<AddInfoScreen> createState() => _AddInfoScreenState();
}

class _AddInfoScreenState extends ConsumerState<AddInfoScreen> {
  final _info = TextEditingController();
  final _source = TextEditingController();

  @override
  void dispose() {
    _info.dispose();
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _info.text.trim().length >= 10 && _source.text.trim().length >= 3;
    final stages = [context.l.stSent, context.l.stReview, context.l.stApproved, context.l.stAll];
    return AppScreen(
      title: context.l.addInfo,
      rafiq: false,
      footer: AppButton(
        context.l.sendForReview,
        onTap:
            ready
                ? () async {
                  await ref.read(accountServiceProvider).callFunction('submit-content', {
                    'kind': 'info',
                    'body': scrubPersonalData(_info.text.trim()),
                    'source': _source.text.trim(),
                  });
                  if (context.mounted) {
                    showNote(context, context.l.sentForReview);
                    context.pop();
                  }
                }
                : null,
      ),
      children: [
        SectionLabel(context.l.infoLabel),
        TextField(
          controller: _info,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: context.l.infoHint),
        ),
        SectionLabel(context.l.sourceRequired),
        TextField(
          controller: _source,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: context.l.sourceHint),
        ),
        SectionLabel(context.l.infoJourney),
        Row(children: [for (final s in stages) Expanded(child: Muted(s, size: 8.6, center: true))]),
        Muted(context.l.infoLimit, center: true),
      ],
    );
  }
}

/// Screen 37. Claims are made through a server function that locks the row, so
/// two members can never hold the same juz.
class FamilyKhatmaScreen extends ConsumerStatefulWidget {
  const FamilyKhatmaScreen({super.key});

  @override
  ConsumerState<FamilyKhatmaScreen> createState() => _FamilyKhatmaScreenState();
}

class _FamilyKhatmaScreenState extends ConsumerState<FamilyKhatmaScreen> {
  int _version = 0;

  Future<void> _claim(int juz) async {
    final res = await ref.read(accountServiceProvider).callFunction('family-khatma', {
      'action': 'claim',
      'juz': juz,
    });
    if (!mounted) return;
    if (res == null) showNote(context, context.l.needAccount);
    setState(() => _version++);
  }

  Future<void> _createOrJoin() async {
    final code = TextEditingController();
    final join = await showAppSheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(context.l.createKhatma, onTap: () => Navigator.pop(context, false)),
          SizedBox(height: 6.u),
          TextField(controller: code, decoration: InputDecoration(hintText: context.l.inviteCode)),
          SizedBox(height: 4.u),
          AppButton(context.l.joinKhatma, tone: ButtonTone.soft, onTap: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (join != null) {
      final res = await ref
          .read(accountServiceProvider)
          .callFunction(
            'family-khatma',
            join ? {'action': 'join', 'code': code.text.trim()} : {'action': 'create'},
          );
      if (mounted && res == null) showNote(context, context.l.needAccount);
      if (mounted) setState(() => _version++);
    }
    code.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: context.l.familyKhatma,
      children: [
        FutureBuilder(
          key: ValueKey(_version),
          future: ref.read(accountServiceProvider).select('juz_claims'),
          builder: (context, snap) {
            final claims = {for (final c in snap.data ?? const <Map<String, dynamic>>[]) c['juz'] as int: c};
            if (claims.isEmpty) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EmptyNote(context.l.khatmaFamilyEmpty, icon: Ic.usersRound),
                  AppButton(context.l.startOrJoin, onTap: _createOrJoin),
                ],
              );
            }
            final done = claims.values.where((c) => c['done'] == true).length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Heading(context.l.juzDone(done), center: true),
                SizedBox(height: 4.u),
                ProgressBar(done / 30),
                SizedBox(height: 6.u),
                GridView.count(
                  crossAxisCount: 6,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4.u,
                  crossAxisSpacing: 4.u,
                  children: [
                    for (var j = 1; j <= 30; j++)
                      Pressable(
                        onTap: claims[j] == null ? () => _claim(j) : null,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8.u),
                            color:
                                claims[j]?['done'] == true
                                    ? context.tone.pineLight
                                    : (claims[j] != null ? context.tone.amberLight : surfaceOf(context)),
                            border: Border.all(color: context.tone.line),
                          ),
                          child: Text(
                            '$j',
                            style: TextStyle(
                              fontSize: 10.u,
                              color: claims[j]?['done'] == true ? Colors.white : (claims[j] != null ? context.tone.ink : inkOf(context)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
        Muted(context.l.khatmaFamilyNote, center: true),
      ],
    );
  }
}

/// Screen 39. Reading other apps' usage needs a platform permission that Apple
/// and Google must approve first, so this explains the state truthfully.
class YourTimeScreen extends ConsumerWidget {
  const YourTimeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScreen(
      title: context.l.yourTimeTitle,
      children: [
        Body(context.l.timeBody),
        InfoCard(color: context.tone.amberLight, child: Body(context.l.timePending, size: 10)),
        const AyahCard(surah: 94, ayah: 5, size: 13),
        AppButton(context.l.openQuranInstead, onTap: () => context.go('/quran')),
      ],
    );
  }
}
