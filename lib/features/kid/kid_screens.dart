import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/content/content.dart';
import 'package:rakatain/core/data/app_store.dart';
import 'package:rakatain/core/db/local_db.dart';
import 'package:rakatain/core/domain/planning.dart';
import 'package:rakatain/core/ui/ui.dart';
import 'package:rakatain/features/quran/quran_common.dart';

const _skins = ['light', 'medium', 'tan', 'deep'];
const _hairs = ['black', 'brown', 'auburn'];
const _outfits = ['teal', 'sun', 'plum'];
const _skinColors = [Color(0xFFF9D7B9), Color(0xFFE8B58C), Color(0xFFC98F63), Color(0xFF8F5E3C)];
const _hairColors = [Color(0xFF2C2230), Color(0xFF5A3A28), Color(0xFF8A4B2A)];
const _outfitColors = [Color(0xFF3FA7A0), Color(0xFFE9A23B), Color(0xFFB48AD6)];

String defaultAvatar(String gender) => '${gender == 'f' ? 'girl' : 'boy'}_light_black_teal';

class KidAvatar extends StatelessWidget {
  const KidAvatar(this.id, {this.size = 60, super.key});

  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/characters/${id ?? 'boy_light_black_teal'}.svg',
    height: size.u,
    excludeFromSemantics: true,
  );
}

class FanousArt extends StatelessWidget {
  const FanousArt({this.size = 60, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/characters/fanous.svg', height: size.u, excludeFromSemantics: true);
}

/// Screen 5. A pseudonym and birth year only, and never without guardian consent.
class AddChildScreen extends ConsumerStatefulWidget {
  const AddChildScreen({this.after, super.key});

  final String? after;

  @override
  ConsumerState<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends ConsumerState<AddChildScreen> {
  final _name = TextEditingController();
  String _gender = 'm';
  int _age = 7;
  bool _letters = true;
  final Set<String> _memorized = {};
  bool _consent = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final store = ref.read(storeProvider);
    final id = await store.saveChild(
      name: _name.text.trim(),
      gender: _gender,
      age: _age,
      knowsLetters: _letters,
      memorized: _memorized.toList(),
      avatar: defaultAvatar(_gender),
    );
    await store.setSetting('consent_child_$id', '${store.now.toIso8601String()}|v1');
    if (mounted) context.pushReplacement('/child/$id/avatar?after=${widget.after ?? 'who'}');
  }

  @override
  Widget build(BuildContext context) {
    final surahs = [context.l.sFatiha, context.l.sIkhlas, context.l.sFalaq, context.l.sNas, context.l.sOther];
    final ready = _consent && _name.text.trim().isNotEmpty;
    return AppScreen(
      title: context.l.addChild,
      rafiq: false,
      // Consent sits with the button so it is never hidden below the fold.
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OptionTile(
            context.l.guardianConsent,
            multi: true,
            selected: _consent,
            onTap: () => setState(() => _consent = !_consent),
          ),
          SizedBox(height: 5.u),
          AppButton(context.l.allDone, onTap: ready ? _save : null),
        ],
      ),
      children: [
        TextField(
          controller: _name,
          maxLength: 20,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: context.l.childName, counterText: ''),
        ),
        Wrap(
          spacing: 6.u,
          runSpacing: 6.u,
          children: [
            Pill(
              context.l.boy,
              size: 11,
              selected: _gender == 'm',
              onTap: () => setState(() => _gender = 'm'),
            ),
            Pill(
              context.l.girl,
              size: 11,
              selected: _gender == 'f',
              onTap: () => setState(() => _gender = 'f'),
            ),
          ],
        ),
        SectionLabel(context.l.ageAsk),
        Wrap(
          spacing: 4.u,
          runSpacing: 6.u,
          children: [
            for (var a = 3; a <= 12; a++)
              Pill('$a', size: 11, selected: _age == a, onTap: () => setState(() => _age = a)),
          ],
        ),
        SectionLabel(context.l.lettersAsk),
        Wrap(
          spacing: 6.u,
          runSpacing: 6.u,
          children: [
            Pill(context.l.yes, size: 11, selected: _letters, onTap: () => setState(() => _letters = true)),
            Pill(
              context.l.notYet,
              size: 11,
              selected: !_letters,
              onTap: () => setState(() => _letters = false),
            ),
          ],
        ),
        SectionLabel(context.l.memorizedAsk),
        Wrap(
          spacing: 4.u,
          runSpacing: 6.u,
          children: [
            for (final s in surahs)
              Pill(
                s,
                size: 10.5,
                selected: _memorized.contains(s),
                onTap:
                    () => setState(() => _memorized.contains(s) ? _memorized.remove(s) : _memorized.add(s)),
              ),
          ],
        ),
      ],
    );
  }
}

class AvatarScreen extends ConsumerStatefulWidget {
  const AvatarScreen({required this.childId, this.after, super.key});

  final String childId;
  final String? after;

  @override
  ConsumerState<AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends ConsumerState<AvatarScreen> {
  String _kind = 'boy';
  int _skin = 0, _hair = 0, _outfit = 0;

  @override
  void initState() {
    super.initState();
    ref.read(storeProvider).profiles().then((all) {
      final child = all.where((p) => p.id == widget.childId).firstOrNull;
      if (child != null && mounted) setState(() => _kind = child.isFemale ? 'girl' : 'boy');
    });
  }

  String get _id => '${_kind}_${_skins[_skin]}_${_hairs[_hair]}_${_outfits[_outfit]}';

  Widget _swatches(String label, List<Color> colors, int selected, ValueChanged<int> onTap) => Row(
    children: [
      SizedBox(width: 44.u, child: Muted(label, size: 10)),
      for (final (i, c) in colors.indexed)
        Padding(
          padding: EdgeInsetsDirectional.only(end: 6.u),
          child: Pressable(
            onTap: () => onTap(i),
            child: AnimatedContainer(
              duration: Motion.fast,
              width: 24.u,
              height: 24.u,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(width: 2.5, color: i == selected ? AppColors.kidPlum : Colors.transparent),
              ),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.kidBackground,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(12.u),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KidTitle(context.l.myLook),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6.u,
                runSpacing: 6.u,
                children: [
                  Pill(
                    context.l.boy,
                    size: 11,
                    selected: _kind == 'boy',
                    onTap: () => setState(() => _kind = 'boy'),
                  ),
                  Pill(
                    context.l.girl,
                    size: 11,
                    selected: _kind == 'girl',
                    onTap: () => setState(() => _kind = 'girl'),
                  ),
                ],
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.medium,
                  child: Center(key: ValueKey(_id), child: KidAvatar(_id, size: 120)),
                ),
              ),
              _swatches(context.l.skinLabel, _skinColors, _skin, (i) => setState(() => _skin = i)),
              SizedBox(height: 7.u),
              _swatches(context.l.headLabel, _hairColors, _hair, (i) => setState(() => _hair = i)),
              SizedBox(height: 7.u),
              _swatches(context.l.clothesLabel, _outfitColors, _outfit, (i) => setState(() => _outfit = i)),
              SizedBox(height: 12.u),
              KidButton(
                context.l.thatsMe,
                onTap: () async {
                  await ref.read(storeProvider).updateChild(widget.childId, avatar: _id);
                  if (!context.mounted) return;
                  context.pushReplacement(switch (widget.after) {
                    'intake' => '/intake',
                    'permissions' => '/permissions',
                    'parents' => '/parents',
                    _ => '/who',
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KidTitle extends StatelessWidget {
  const _KidTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 4.u),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: AppFonts.kid,
        fontSize: 16.u,
        fontWeight: FontWeight.w800,
        color: AppColors.kidPlum,
      ),
    ),
  );
}

/// Screen 10.
class WhoScreen extends ConsumerWidget {
  const WhoScreen({super.key});

  Future<void> _enter(BuildContext context, WidgetRef ref, Profile p) async {
    await ref.read(storeProvider).setSetting('active_profile', p.id);
    if (context.mounted) context.go(p.isChild ? '/kid' : '/home');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider).value ?? const <Profile>[];
    final now = DateTime.now();
    return AppScreen(
      title: context.l.whoTitle,
      rafiq: false,
      children: [
        for (final p in profiles)
          AppCard(
            onTap: () => _enter(context, ref, p),
            child: Row(
              children: [
                p.isChild
                    ? KidAvatar(p.avatar, size: 34)
                    : Avatar((p.name ?? '').isEmpty ? '·' : p.name!.characters.first, size: 30),
                SizedBox(width: 8.u),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Heading(p.isChild ? (p.name ?? '') : context.l.forMyself),
                      Muted(p.isChild ? context.l.ageYears(p.ageOn(now)) : (p.name ?? '')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        AppButton(
          context.l.addChild,
          icon: Ic.plus,
          tone: ButtonTone.soft,
          onTap: () => context.push('/child/add'),
        ),
      ],
    );
  }
}

final _kidProfileProvider = storeQuery((s, _) => s.activeProfile());
final _kidStarsProvider = FutureProvider.family<int, String>((ref, id) {
  ref.watch(revisionProvider);
  return ref.read(storeProvider).kidStars(id);
});
final _kidLogProvider = FutureProvider.family<List<DbRow>, String>((ref, id) {
  ref.watch(revisionProvider);
  return ref.read(storeProvider).kidProgress(id);
});

/// Shell of the child interface: four tabs and no way into adult screens except
/// the parents' gate. This surface makes no network calls except verse audio.
class KidShell extends ConsumerStatefulWidget {
  const KidShell({super.key});

  @override
  ConsumerState<KidShell> createState() => _KidShellState();
}

class _KidShellState extends ConsumerState<KidShell> {
  int _tab = 0;
  int _usedMinutes = 0;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    _tick(counting: false);
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _tick({bool counting = true}) async {
    final store = ref.read(storeProvider);
    final profile = await store.activeProfile();
    if (profile == null) return;
    final key = 'kid_minutes_${profile.id}_${dateKey(store.now)}';
    final used = (int.tryParse(await store.setting(key) ?? '') ?? 0) + (counting ? 1 : 0);
    if (counting) await store.setSetting(key, '$used');
    if (mounted) setState(() => _usedMinutes = used);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(_kidProfileProvider).value;
    if (profile == null) return const Scaffold();
    final girl = profile.isFemale;
    final accent = girl ? AppColors.kidPink : AppColors.kidSun;
    final border = girl ? AppColors.kidPinkBorder : AppColors.kidBorder;
    if (_usedMinutes >= (profile.dailyLimit ?? 20)) {
      return Scaffold(
        backgroundColor: girl ? AppColors.kidGirlBackground : AppColors.kidBackground,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(14.u),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: FanousArt(size: 90)),
                SizedBox(height: 10.u),
                _KidText(context.l.kidEnough, size: 15, bold: true, center: true),
                SizedBox(height: 14.u),
                Center(
                  child: Pressable(
                    onTap: () => context.push('/parents/gate'),
                    child: Padding(
                      padding: EdgeInsets.all(5.u),
                      child: _KidText(context.l.forParents, size: 9),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final tabs = [
      (Ic.star, context.l.kidTabMission),
      (Ic.bookHeart, context.l.kidTabQuran),
      (Ic.moonStar, context.l.kidTabTales),
      (Ic.award, context.l.kidTabStars),
    ];
    return Scaffold(
      backgroundColor: girl ? AppColors.kidGirlBackground : AppColors.kidBackground,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: Motion.medium,
          child: KeyedSubtree(
            key: ValueKey(_tab),
            child: switch (_tab) {
              0 => _MissionTab(profile: profile, onQuran: () => setState(() => _tab = 1)),
              1 => _QuranTab(profile: profile),
              2 => _TalesTab(profile: profile),
              _ => _StarsTab(profile: profile),
            },
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: border, width: 2)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 46.u,
            child: Row(
              children: [
                for (final (i, (icon, label)) in tabs.indexed)
                  Expanded(
                    child: Pressable(
                      onTap: () => setState(() => _tab = i),
                      semanticLabel: label,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: Motion.fast,
                            width: 28.u,
                            height: 24.u,
                            decoration: BoxDecoration(
                              color: i == _tab ? accent : Colors.transparent,
                              borderRadius: BorderRadius.circular(9.u),
                            ),
                            child: Icon(
                              icon,
                              size: 15.u,
                              color: i == _tab ? AppColors.kidPlum : AppColors.kidMuted,
                            ),
                          ),
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: AppFonts.kid,
                              fontSize: 9.u,
                              fontWeight: FontWeight.w700,
                              color: i == _tab ? AppColors.kidPlum : AppColors.kidMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KidCard extends StatelessWidget {
  const _KidCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: EdgeInsets.all(9.u),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.u),
        border: Border.all(color: AppColors.kidBorder, width: 2),
      ),
      child: child,
    ),
  );
}

class _KidText extends StatelessWidget {
  const _KidText(this.text, {this.size = 12, this.bold = false, this.center = false});
  final String text;
  final double size;
  final bool bold;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(
      fontFamily: AppFonts.kid,
      fontSize: size.u,
      height: 1.4,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: AppColors.kidPlum,
    ),
  );
}

class _KidList extends StatelessWidget {
  const _KidList({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.all(11.u),
    children: [for (final c in children) Padding(padding: EdgeInsets.only(bottom: 7.u), child: c)],
  );
}

class _MissionTab extends ConsumerWidget {
  const _MissionTab({required this.profile, required this.onQuran});
  final Profile profile;
  final VoidCallback onQuran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kid = ref.watch(contentProvider).kid;
    final missions = (kid['missions'] as List).cast<Json>();
    final m = missions[DateTime.now().difference(DateTime(2026)).inDays % missions.length];
    final stars = ref.watch(_kidStarsProvider(profile.id)).value ?? 0;
    final log = ref.watch(_kidLogProvider(profile.id)).value ?? const <DbRow>[];
    final today = dateKey(DateTime.now());
    final pending = log.where((r) => r['kind'] == 'parent_task' && r['ref'] == today).firstOrNull;
    return _KidList(
      children: [
        Row(
          children: [
            KidAvatar(profile.avatar, size: 44),
            SizedBox(width: 7.u),
            Expanded(child: _KidText(context.l.kidHello(profile.name ?? ''), size: 15, bold: true)),
            Icon(Ic.star, size: 15.u, color: AppColors.kidSunShade),
            SizedBox(width: 2.u),
            _KidText('$stars', bold: true),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const FanousArt(size: 44),
            SizedBox(width: 6.u),
            Expanded(child: _KidCard(child: _KidText(m['line'] as String, size: 11))),
          ],
        ),
        _KidCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _KidText(context.l.kidTodayMission, size: 10),
              _KidText(m['title'] as String, size: 14, bold: true),
              SizedBox(height: 6.u),
              KidButton(
                context.l.kidLetsGo,
                tone: profile.isFemale ? KidTone.pink : KidTone.sun,
                onTap: onQuran,
              ),
            ],
          ),
        ),
        _KidCard(
          onTap:
              pending != null
                  ? null
                  : () =>
                      ref.read(storeProvider).addKidStars(profile.id, 'parent_task', today, state: 'pending'),
          child: Row(
            children: [
              Icon(
                pending == null
                    ? Ic.heartHandshake
                    : (pending['state'] == 'done' ? Ic.circleCheck : Ic.clock),
                size: 15.u,
                color: AppColors.kidPlum,
              ),
              SizedBox(width: 6.u),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _KidText(context.l.kidWithParent, size: 10),
                    _KidText(m['parent'] as String, size: 11, bold: true),
                    if (pending != null && pending['state'] == 'pending')
                      _KidText(context.l.kidWaitParent, size: 9),
                  ],
                ),
              ),
            ],
          ),
        ),
        Center(
          child: Pressable(
            onTap: () => context.push('/parents/gate'),
            child: Padding(padding: EdgeInsets.all(5.u), child: _KidText(context.l.forParents, size: 9)),
          ),
        ),
      ],
    );
  }
}

class _QuranTab extends ConsumerStatefulWidget {
  const _QuranTab({required this.profile});
  final Profile profile;

  @override
  ConsumerState<_QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends ConsumerState<_QuranTab> {
  int _repeat = 0;
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(contentProvider);
    final missions = (content.kid['missions'] as List).cast<Json>();
    final m = missions[DateTime.now().difference(DateTime(2026)).inDays % missions.length];
    final s = m['s'] as int;
    final a = m['a'] as int;
    final words = content.quran.ayah(s, a).split(' ');
    final next =
        words.length > 1
            ? words.last
            : content.quran.ayah(s, a < content.quran.surah(s).count ? a + 1 : 1).split(' ').first;
    final decoy = content.quran.ayah(114, 2).split(' ').last;
    final options = next == decoy ? [next] : ([next, decoy]..sort());
    return _KidList(
      children: [
        _KidTitle(context.l.kidRepeatTogether),
        _KidCard(
          child: Column(
            children: [
              Text(
                content.quran.slice(s, a, 0, null, mark: true),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: AppFonts.quran,
                  fontSize: 17.u,
                  height: 2.1,
                  color: AppColors.kidPlum,
                ),
              ),
              RefLine(context.ayahLabel(s, a)),
            ],
          ),
        ),
        _KidText(context.l.kidHearThenSay, center: true),
        Center(child: _KidText(context.l.xOfY(_repeat, 3), bold: true)),
        Row(
          children: [
            Expanded(
              child: KidButton(
                context.l.listen,
                icon: Ic.volume2,
                tone: KidTone.sky,
                onTap: () => ref.read(quranAudioProvider).playAyah(context, s, a),
              ),
            ),
            SizedBox(width: 6.u),
            Expanded(
              child: KidButton(
                context.l.kidSay,
                icon: Ic.mic,
                tone: KidTone.leaf,
                onTap: () async {
                  final next = _repeat + 1;
                  setState(() => _repeat = next.clamp(0, 3));
                  if (next == 3) {
                    await ref.read(storeProvider).addKidStars(widget.profile.id, 'mission', '$s:$a');
                    if (context.mounted) showNote(context, context.l.kidStarWon);
                  }
                },
              ),
            ),
          ],
        ),
        if (words.length > 1)
          _KidCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KidText(context.l.kidNextWord, bold: true, center: true),
                Text(
                  words.sublist(0, words.length - 1).join(' '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppFonts.quran,
                    fontSize: 14.u,
                    height: 2,
                    color: AppColors.kidPlum,
                  ),
                ),
                for (final (i, o) in options.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: 5.u),
                    child: KidButton(
                      o,
                      tone: _picked == i ? (o == next ? KidTone.leaf : KidTone.coral) : KidTone.sky,
                      onTap: () => setState(() => _picked = i),
                    ),
                  ),
                if (_picked != null && options[_picked!] != next)
                  Padding(
                    padding: EdgeInsets.only(top: 5.u),
                    child: _KidText(context.l.kidTryAgain, center: true),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TalesTab extends ConsumerStatefulWidget {
  const _TalesTab({required this.profile});
  final Profile profile;

  @override
  ConsumerState<_TalesTab> createState() => _TalesTabState();
}

class _TalesTabState extends ConsumerState<_TalesTab> {
  int _cat = 0;
  Json? _open;

  @override
  Widget build(BuildContext context) {
    const cats = ['animals', 'prophets', 'women'];
    final stories = ref.watch(contentProvider).stories.where((s) => s['cat'] == cats[_cat]).toList();
    final values = (ref.watch(contentProvider).kid['values'] as List).cast<String>();
    if (_open != null) {
      final refs = (_open!['refs'] as List).cast<List<dynamic>>();
      final first = refs.first;
      return _KidList(
        children: [
          _KidTitle(_open!['title'] as String),
          Center(child: FanousArt(size: 60)),
          if (_open!['kidLine'] != null) _KidCard(child: _KidText(_open!['kidLine'] as String, center: true)),
          KidButton(
            context.l.kidPlayTale,
            icon: Ic.play,
            tone: KidTone.sky,
            onTap:
                () => ref
                    .read(quranAudioProvider)
                    .playRange(context, first[0] as int, first[1] as int, first[2] as int),
          ),
          _KidCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KidText(context.l.kidTookWhat, bold: true, center: true),
                for (final v in values)
                  Padding(
                    padding: EdgeInsets.only(top: 5.u),
                    child: KidButton(
                      v,
                      tone: KidTone.leaf,
                      onTap: () async {
                        final store = ref.read(storeProvider);
                        await store.addKidStars(widget.profile.id, 'tale', _open!['key'] as String);
                        await store.setSetting('kid_value_${widget.profile.id}', v);
                        if (mounted) setState(() => _open = null);
                      },
                    ),
                  ),
              ],
            ),
          ),
          _KidText(context.l.kidScreenOff, size: 9, center: true),
          KidButton(context.l.back, tone: KidTone.sky, onTap: () => setState(() => _open = null)),
        ],
      );
    }
    return _KidList(
      children: [
        _KidTitle(context.l.kidTabTales),
        Segmented(
          items: [context.l.catAnimals, context.l.catProphets, context.l.catWomen],
          selected: _cat,
          onChanged: (v) => setState(() => _cat = v),
        ),
        for (final s in stories)
          _KidCard(
            onTap: () => setState(() => _open = s),
            child: Row(
              children: [
                Icon(Ic.moonStar, size: 15.u, color: AppColors.kidPlum),
                SizedBox(width: 7.u),
                Expanded(child: _KidText(s['title'] as String, bold: true)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Screens 45, 46. Stars reward effort and are never compared with anyone.
class _StarsTab extends ConsumerWidget {
  const _StarsTab({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stars = ref.watch(_kidStarsProvider(profile.id)).value ?? 0;
    final value = ref.watch(_kidValueProvider(profile.id)).value;
    final habit = ref.watch(_kidHabitProvider).value;
    return _KidList(
      children: [
        _KidTitle(context.l.kidTabStars),
        _KidCard(
          child: Column(
            children: [
              Icon(Ic.star, size: 34.u, color: AppColors.kidSun),
              _KidText('$stars', size: 28, bold: true),
              _KidText(context.l.kidSkyGlows, size: 11),
              _KidText(context.l.kidEarned, size: 9),
            ],
          ),
        ),
        if (value != null)
          _KidCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KidText(context.l.kidMyTrait, size: 10, center: true),
                _KidText(value, bold: true, center: true),
              ],
            ),
          ),
        if (habit != null)
          _KidCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KidText(habit.title, bold: true, center: true),
                SizedBox(height: 3.u),
                KidButton(
                  context.l.kidSaidIt,
                  tone: KidTone.leaf,
                  onTap: () async {
                    final store = ref.read(storeProvider);
                    await store.markHabit(habit.id, store.now, 'done');
                    await store.addKidStars(profile.id, 'habit', dateKey(store.now));
                  },
                ),
                _KidText(context.l.kidForgot, size: 9, center: true),
              ],
            ),
          ),
        _KidText(context.l.kidEnough, center: true),
      ],
    );
  }
}

final _kidValueProvider = FutureProvider.family<String?, String>((ref, id) {
  ref.watch(revisionProvider);
  return ref.read(storeProvider).setting('kid_value_$id');
});
final _kidHabitProvider = storeQuery((s, _) => s.activeHabit(kind: 'child'));

/// Screen 47: an arithmetic check, then the parent's PIN.
class ParentGateScreen extends ConsumerStatefulWidget {
  const ParentGateScreen({super.key});

  @override
  ConsumerState<ParentGateScreen> createState() => _ParentGateScreenState();
}

class _ParentGateScreenState extends ConsumerState<ParentGateScreen> {
  late final int _a = 3 + DateTime.now().second % 6;
  late final int _b = 4 + DateTime.now().minute % 5;
  String _entry = '';
  bool _passedMath = false;
  String? _firstPin;

  Future<void> _digit(String d) async {
    final next = _entry + d;
    if (!_passedMath) {
      final expected = '${_a * _b}';
      if (next.length < expected.length) {
        setState(() => _entry = next);
      } else if (next == expected) {
        setState(() {
          _passedMath = true;
          _entry = '';
        });
      } else {
        setState(() => _entry = '');
      }
      return;
    }
    if (next.length < 4) {
      setState(() => _entry = next);
      return;
    }
    final store = ref.read(storeProvider);
    final adult = await store.adultProfile();
    final saved = adult?.pin;
    if (saved == null) {
      if (_firstPin == null) {
        setState(() {
          _firstPin = next;
          _entry = '';
        });
      } else if (_firstPin == next) {
        await store.setParentPin(next);
        if (mounted) context.pushReplacement('/parents');
      } else {
        setState(() {
          _firstPin = null;
          _entry = '';
        });
      }
    } else if (saved == next) {
      if (mounted) context.pushReplacement('/parents');
    } else {
      setState(() => _entry = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPin = ref.watch(adultProfileProvider).value?.pin != null;
    final prompt =
        !_passedMath
            ? context.l.solveThis
            : (hasPin ? context.l.enterPin : (_firstPin == null ? context.l.createPin : context.l.repeatPin));
    return AppScreen(
      title: context.l.forParents,
      rafiq: false,
      children: [
        Heading(prompt, size: 12, center: true),
        if (!_passedMath)
          Text(
            '$_a × $_b = ${_entry.isEmpty ? '?' : _entry}',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26.u, fontWeight: FontWeight.w700, color: AppColors.pine),
          )
        else
          Text(
            '•' * _entry.length,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26.u, color: AppColors.pine),
          ),
        SizedBox(height: 6.u),
        Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6.u,
            crossAxisSpacing: 6.u,
            childAspectRatio: 1.7,
            children: [
              for (final d in const ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', ''])
                d.isEmpty
                    ? const SizedBox.shrink()
                    : AppCard(
                      onTap: () => _digit(d),
                      padding: EdgeInsets.zero,
                      child: Center(
                        child: Text(d, style: TextStyle(fontSize: 16.u, fontWeight: FontWeight.w600)),
                      ),
                    ),
            ],
          ),
        ),
        AppButton(context.l.backToKid, tone: ButtonTone.text, onTap: () => context.pop()),
      ],
    );
  }
}

/// Screen 48: scoped to this family's children on this phone.
class ParentDashboardScreen extends ConsumerStatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  ConsumerState<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends ConsumerState<ParentDashboardScreen> {
  String? _childId;

  @override
  Widget build(BuildContext context) {
    final children =
        (ref.watch(profilesProvider).value ?? const <Profile>[]).where((p) => p.isChild).toList();
    if (children.isEmpty) {
      return AppScreen(
        title: context.l.parentDashboard,
        children: [
          EmptyNote(context.l.noChildren),
          AppButton(context.l.addChild, onTap: () => context.push('/child/add')),
        ],
      );
    }
    final child = children.firstWhere((c) => c.id == _childId, orElse: () => children.first);
    final log = ref.watch(_kidLogProvider(child.id)).value ?? const <DbRow>[];
    final weekAgo = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final week = log.where((r) => (r['at']! as int) > weekAgo).toList();
    final tales = week.where((r) => r['kind'] == 'tale').length;
    final missions = week.where((r) => r['kind'] == 'mission').length;
    final pending = log.where((r) => r['kind'] == 'parent_task' && r['state'] == 'pending').toList();
    final store = ref.read(storeProvider);
    return AppScreen(
      title: context.l.parentDashboard,
      trailing: BarIcon(
        Ic.house,
        label: context.l.tabHome,
        onTap: () async {
          final adult = await store.adultProfile();
          await store.setSetting('active_profile', adult?.id);
          if (context.mounted) context.go('/home');
        },
      ),
      children: [
        Segmented(
          items: [for (final c in children) context.l.nameAge(c.name ?? '', c.ageOn(DateTime.now()))],
          selected: children.indexOf(child),
          onChanged: (v) => setState(() => _childId = children[v].id),
        ),
        AppCard(
          child: Column(
            children: [
              SectionLabel(context.l.thisWeek),
              KeyValueRow(context.l.kidMissions, '$missions'),
              KeyValueRow(context.l.kidHeard, context.l.nTales(tales)),
            ],
          ),
        ),
        if (pending.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Heading(context.l.approvals),
                Body(context.l.prayedWithYou, size: 10),
                SizedBox(height: 4.u),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(context.l.yes, onTap: () => store.setKidState(pending.first, 'done')),
                    ),
                    SizedBox(width: 5.u),
                    Expanded(
                      child: AppButton(
                        context.l.notYet,
                        tone: ButtonTone.outline,
                        onTap: () => store.setKidState(pending.first, 'declined'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeyValueRow(context.l.dailyLimit, context.l.nMinute(child.dailyLimit ?? 20)),
              Segmented(
                items: const ['15', '20', '30', '45'],
                selected: const [15, 20, 30, 45].indexOf(child.dailyLimit ?? 20).clamp(0, 3),
                onChanged: (v) => store.updateChild(child.id, dailyLimit: const [15, 20, 30, 45][v]),
              ),
            ],
          ),
        ),
        AppButton(
          context.l.editLook,
          tone: ButtonTone.soft,
          onTap: () => context.push('/child/${child.id}/avatar?after=parents'),
        ),
        AppButton(
          context.l.startChildHabit,
          tone: ButtonTone.soft,
          onTap: () => context.push('/flow/childhabit?then=${Uri.encodeComponent('/child-habit/summary')}'),
        ),
        AppButton(
          context.l.openChild,
          onTap: () async {
            await store.setSetting('active_profile', child.id);
            if (context.mounted) context.go('/kid');
          },
        ),
      ],
    );
  }
}

class ChildHabitSummaryScreen extends ConsumerWidget {
  const ChildHabitSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(_childHabitAnswers).value ?? const {};
    final habit = answers[0] ?? context.l.chDefaultHabit;
    final who = answers[2] ?? context.l.chDefaultWho;
    final when = answers[3] ?? context.l.slotSleep;
    return AppScreen(
      title: context.l.choicesSummary,
      rafiq: false,
      footer: AppButton(
        context.l.start,
        onTap: () async {
          await ref.read(storeProvider).startHabit(title: habit, kind: 'child');
          if (context.mounted) context.pop();
        },
      ),
      children: [
        Muted(context.l.summaryNote, size: 10),
        AppCard(
          child: Column(
            children: [
              KeyValueRow(context.l.sumHabit, habit),
              KeyValueRow(context.l.withWhom, who),
              KeyValueRow(context.l.sumWhen, when),
              KeyValueRow(context.l.ifMissed, context.l.noPunish),
            ],
          ),
        ),
      ],
    );
  }
}

final _childHabitAnswers = storeQuery((s, _) => s.answers('childhabit'));
