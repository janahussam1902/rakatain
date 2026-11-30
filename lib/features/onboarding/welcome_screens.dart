import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';

class LogoMark extends StatelessWidget {
  const LogoMark({this.size = 64, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size.u * 0.22),
    child: Image.asset(
      'assets/brand/logo.png',
      width: size.u,
      height: size.u,
      semanticLabel: context.l.appName,
    ),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(14.u),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Reveal(child: Center(child: QuranText(context.l.basmala, size: 13))),
              SizedBox(height: 14.u),
              const Reveal(index: 1, child: Center(child: LogoMark(size: 84))),
              SizedBox(height: 12.u),
              Reveal(index: 2, child: Heading(context.l.appName, size: 24, center: true)),
              SizedBox(height: 4.u),
              Reveal(
                index: 3,
                child: Text(
                  context.l.tagline,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.u, fontWeight: FontWeight.w600, color: AppColors.amber),
                ),
              ),
              SizedBox(height: 8.u),
              Reveal(index: 4, child: Muted(context.l.welcomeBody, size: 11, center: true)),
              const Spacer(),
              AppButton(context.l.start, onTap: () => context.push('/signup')),
              SizedBox(height: 4.u),
              AppButton(
                context.l.haveAccount,
                tone: ButtonTone.text,
                onTap: () => context.push('/signup/email?existing=1'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SignupScreen extends ConsumerWidget {
  const SignupScreen({super.key});

  Future<void> _social(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(AccountService) signIn,
  ) async {
    final account = ref.read(accountServiceProvider);
    if (account.status == AccountStatus.offline) {
      showNote(context, context.l.accountOffline);
      return;
    }
    await signIn(account);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppScreen(
      title: context.l.signupTitle,
      rafiq: false,
      gap: 7,
      children: [
        Heading(context.l.signupHow, size: 15),
        AppCard(
          onTap: () => context.push('/signup/email'),
          child: Row(
            children: [
              Icon(Ic.zap, size: 16.u, color: AppColors.amber),
              SizedBox(width: 8.u),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Heading(context.l.signupQuick), Muted(context.l.signupQuickBody)],
                ),
              ),
            ],
          ),
        ),
        AppCard(
          onTap: () async {
            await ref.read(storeProvider).setSetting('signup_mode', 'full');
            if (context.mounted) context.push('/audience');
          },
          child: Row(
            children: [
              Icon(Ic.clipboardList, size: 16.u, color: AppColors.pine),
              SizedBox(width: 8.u),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Heading(context.l.signupFull), Muted(context.l.signupFullBody)],
                ),
              ),
            ],
          ),
        ),
        Center(child: Muted(context.l.or)),
        AppButton(
          context.l.continueGoogle,
          tone: ButtonTone.outline,
          onTap: () => _social(context, ref, (a) => a.signInWithGoogle()),
        ),
        AppButton(
          context.l.continueApple,
          tone: ButtonTone.outline,
          onTap: () => _social(context, ref, (a) => a.signInWithApple()),
        ),
        Muted(context.l.agreeTerms, size: 9, center: true),
      ],
    );
  }
}

class EmailScreen extends ConsumerStatefulWidget {
  const EmailScreen({this.existing = false, super.key});

  final bool existing;

  @override
  ConsumerState<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends ConsumerState<EmailScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _busy = false;
  bool _codeSent = false;

  static final _valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (!_valid.hasMatch(email)) {
      showNote(context, context.l.emailInvalid);
      return;
    }
    final account = ref.read(accountServiceProvider);
    final store = ref.read(storeProvider);
    setState(() => _busy = true);
    try {
      if (account.status != AccountStatus.offline && !_codeSent && widget.existing) {
        await account.sendEmailCode(email);
        if (mounted) setState(() => _codeSent = true);
        return;
      }
      if (_codeSent) {
        final ok = await account.verifyEmailCode(email, _code.text.trim());
        if (!ok) {
          if (mounted) showNote(context, context.l.codeWrong);
          return;
        }
        await store.setFlag('email_verified', true);
      } else if (account.status != AccountStatus.offline) {
        await account.sendEmailCode(email);
      }
      await store.setSetting('email', email);
      await store.setSetting('signup_mode', 'quick');
      await store.setSetting('next_intake_at', store.now.add(const Duration(hours: 48)).toIso8601String());
      if (mounted) context.push(widget.existing ? '/who' : '/audience');
    } catch (_) {
      if (mounted) showNote(context, context.l.networkError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      title: widget.existing ? context.l.signIn : context.l.signupQuick,
      rafiq: false,
      footer: AppButton(context.l.enter, busy: _busy, onTap: _submit),
      children: [
        Heading(context.l.emailAsk, size: 15),
        TextField(
          controller: _email,
          enabled: !_codeSent,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(hintText: 'name@example.com'),
        ),
        if (_codeSent)
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(hintText: context.l.codeHint),
          ),
        Muted(context.l.emailWhy),
        InfoCard(child: Body(context.l.emailLater, size: 10)),
        Muted(context.l.emailVerifyLater),
      ],
    );
  }
}

class AudienceScreen extends ConsumerStatefulWidget {
  const AudienceScreen({super.key});

  @override
  ConsumerState<AudienceScreen> createState() => _AudienceScreenState();
}

class _AudienceScreenState extends ConsumerState<AudienceScreen> {
  final _name = TextEditingController();
  String _gender = 'm';
  bool _withChild = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final store = ref.read(storeProvider);
    await store.saveAdult(name: _name.text.trim().isEmpty ? null : _name.text.trim(), gender: _gender);
    final quick = await store.setting('signup_mode') == 'quick';
    if (!mounted) return;
    if (_withChild) {
      context.push('/child/add?after=${quick ? 'permissions' : 'intake'}');
    } else {
      context.push(quick ? '/permissions' : '/intake');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreen(
      rafiq: false,
      footer: AppButton(context.l.next, onTap: _next),
      children: [
        Heading(context.l.audienceTitle, size: 15),
        Muted(context.l.audienceBody, size: 10),
        OptionTile(
          context.l.audienceSelf,
          selected: !_withChild,
          onTap: () => setState(() => _withChild = false),
        ),
        OptionTile(
          context.l.audienceFamily,
          selected: _withChild,
          onTap: () => setState(() => _withChild = true),
        ),
        Muted(context.l.audienceNote),
        SectionLabel(context.l.audienceNameLabel),
        TextField(
          controller: _name,
          maxLength: 24,
          decoration: InputDecoration(hintText: context.l.audienceNameHint, counterText: ''),
        ),
        Wrap(
          spacing: 6.u,
          runSpacing: 4.u,
          children: [
            Pill(context.l.genderMale, selected: _gender == 'm', onTap: () => setState(() => _gender = 'm')),
            Pill(
              context.l.genderFemale,
              selected: _gender == 'f',
              onTap: () => setState(() => _gender = 'f'),
            ),
          ],
        ),
        Muted(context.l.audienceGenderWhy),
      ],
    );
  }
}
