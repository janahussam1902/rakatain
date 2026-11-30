import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/ui/ui.dart';

/// Opens [destination], first walking through the section's questions the first
/// time the user reaches it. Skipped questions never come back on their own.
extension SectionIntro on BuildContext {
  Future<void> openWithIntro(WidgetRef ref, String part, String destination) async {
    final seen = await ref.read(storeProvider).flag('flow_$part');
    if (!mounted) return;
    push(seen ? destination : '/flow/$part?then=${Uri.encodeComponent(destination)}');
  }
}

/// One question at a time, then a short reply with its verse or hadith.
class FlowScreen extends ConsumerStatefulWidget {
  const FlowScreen({required this.part, required this.then, this.only, super.key});

  final String part;
  final String then;
  final int? only;

  @override
  ConsumerState<FlowScreen> createState() => _FlowScreenState();
}

class _FlowScreenState extends ConsumerState<FlowScreen> {
  int _index = 0;
  bool _showingReply = false;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _index = widget.only ?? 0;
  }

  Future<void> _submit() async {
    final part = ref.read(contentProvider).parts[widget.part]!;
    await ref.read(storeProvider).saveAnswer(widget.part, _index, _selected.join('|'));
    if (mounted) setState(() => _showingReply = true);
    assert(part.questions.isNotEmpty);
  }

  Future<void> _next({bool skipped = false}) async {
    final part = ref.read(contentProvider).parts[widget.part]!;
    final last = widget.only != null || _index >= part.questions.length - 1;
    if (last) {
      if (widget.only == null) await ref.read(storeProvider).setFlag('flow_${widget.part}', true);
      if (mounted) context.pushReplacement(widget.then);
      return;
    }
    setState(() {
      _index++;
      _selected.clear();
      _showingReply = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final part = ref.watch(contentProvider).parts[widget.part]!;
    final question = part.questions[_index];
    return AppScreen(
      title: part.label,
      rafiq: false,
      footer:
          _showingReply
              ? AppButton(context.l.continueLabel, onTap: _next)
              : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(context.l.continueLabel, onTap: _selected.isEmpty ? null : _submit),
                  AppButton(context.l.skip, tone: ButtonTone.text, onTap: () => _next(skipped: true)),
                ],
              ),
      children: [
        ProgressBar((_index + (_showingReply ? 1 : 0)) / part.questions.length, height: 4),
        AnimatedSwitcher(duration: Motion.medium, child: _showingReply ? _reply(question) : _ask(question)),
      ],
    );
  }

  Widget _ask(dynamic question) {
    return Column(
      key: ValueKey('q$_index'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 6.u),
        Heading(question.text as String, size: 15),
        SizedBox(height: 9.u),
        for (final option in question.options as List<String>)
          Padding(
            padding: EdgeInsets.only(bottom: 6.u),
            child: OptionTile(
              option,
              multi: question.multi as bool,
              selected: _selected.contains(option),
              onTap:
                  () => setState(() {
                    if (question.multi as bool) {
                      if (!_selected.remove(option) && _selected.length < 2) _selected.add(option);
                    } else {
                      _selected
                        ..clear()
                        ..add(option);
                    }
                  }),
            ),
          ),
        Muted(context.l.noWrongAnswer, center: true),
      ],
    );
  }

  Widget _reply(dynamic question) {
    final replies = question.replies as Map<String, String>;
    final text = replies[_selected.first] ?? context.l.flowDefaultReply;
    return Column(
      key: ValueKey('r$_index'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 26.u),
        Reveal(child: Heading(text, size: 14, center: true)),
        SizedBox(height: 14.u),
        Reveal(index: 2, child: EvidenceCard(question.evidence)),
      ],
    );
  }
}
