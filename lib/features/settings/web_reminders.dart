import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/core/platform/services.dart';
import 'package:rakatain/core/ui/ui.dart';

/// Public half of the VAPID key pair; the private half lives on the server.
const _vapidKey = String.fromEnvironment('VAPID_PUBLIC_KEY');
const _onKey = 'web_push';
const _offerHiddenKey = 'push_offer_hidden';

/// Web push needs the browser's support, a server key in this build and a
/// backend to send from.
final webRemindersAvailableProvider = Provider<bool>(
  (ref) =>
      ref.watch(isWebProvider) &&
      _vapidKey.isNotEmpty &&
      ref.watch(pushServiceProvider).supported &&
      ref.watch(accountServiceProvider).status != AccountStatus.offline,
);

final webRemindersOnProvider = storeQuery((s, _) async => await s.setting(_onKey) == '1');
final _offerHiddenProvider = storeQuery((s, _) async => await s.setting(_offerHiddenKey) == '1');

Future<void> setWebReminders(BuildContext context, WidgetRef ref, {required bool on}) async {
  final l = context.l;
  final push = ref.read(pushServiceProvider);
  final account = ref.read(accountServiceProvider);
  final store = ref.read(storeProvider);
  try {
    if (on) {
      final subscription = await push.subscribe(_vapidKey);
      if (subscription == null) {
        if (context.mounted) showNote(context, l.pushRefused);
        return;
      }
      final saved = await account.callFunction('push-subscribe', {
        'subscription': jsonDecode(subscription),
        'timeZone': push.timeZone,
      }, public: true);
      if (saved == null) throw StateError('not saved');
      await store.setSetting(_onKey, '1');
      if (context.mounted) showNote(context, l.pushOn);
    } else {
      final endpoint = await push.unsubscribe();
      if (endpoint != null) await account.callFunction('push-subscribe', {'remove': endpoint}, public: true);
      await store.setSetting(_onKey, null);
    }
  } on Object {
    if (context.mounted) showNote(context, l.networkError);
  }
}

/// A one-time offer on the home screen to turn the reminders on.
class WebRemindersCard extends ConsumerWidget {
  const WebRemindersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show =
        ref.watch(webRemindersAvailableProvider) &&
        !(ref.watch(webRemindersOnProvider).value ?? true) &&
        !(ref.watch(_offerHiddenProvider).value ?? true);
    if (!show) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FeatureArt(Ic.bellRing, size: 12),
              SizedBox(width: 8.u),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Heading(context.l.pushTitle, size: 11), Muted(context.l.pushBody, size: 9.5)],
                ),
              ),
            ],
          ),
          SizedBox(height: 6.u),
          AppButton(context.l.pushAction, onTap: () => setWebReminders(context, ref, on: true)),
          AppButton(
            context.l.installLater,
            tone: ButtonTone.text,
            onTap: () => unawaited(ref.read(storeProvider).setSetting(_offerHiddenKey, '1')),
          ),
        ],
      ),
    );
  }
}
