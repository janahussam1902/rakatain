# Release checklist

The code cannot settle these. Each needs a person or an account.

## Must happen before anyone outside the team installs it

- [ ] Religious reviewer signs off every item in `docs/CONTENT_REVIEW.md`, including hadith numbers and wording.
- [ ] Quran text licence confirmed and text compared with a second independent source by the reviewer.
- [ ] Tafsir licence confirmed. Verse 1 of each surah has no tafsir yet because the source data held surah introductions there; fill them from a clean source.
- [ ] Rights confirmed for each reciter in `lib/core/content/reciters.dart`, and a sample of each reciter's audio listened to. The edition names and bitrates need checking on a device.
- [ ] Lawyer reviews privacy policy, child consent text, Egyptian data law 151/2020, and fatwa law 86/2025 before the `ask_sheikh` flag is enabled.
- [ ] Security review against OWASP MASVS.

## Accounts and keys

- [ ] Supabase: create staging and production projects, run `supabase db push`, deploy functions, set secrets: `CEREBRAS_API_KEY`, `GROQ_API_KEY`, `OPENROUTER_API_KEY`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`, `TELEGRAM_WEBHOOK_SECRET`.
- [ ] Read each AI provider's current terms, confirm model names, then enable rows in `ai_providers`.
- [ ] Google and Apple sign-in configured in Supabase, redirect `com.rakatain.app://login-callback`.
- [ ] Android signing: `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
- [ ] Apple Developer account, bundle id `com.rakatain.app`, signing on the Mac or Codemagic.

## Must be tested on real devices

- [ ] Fajr alarm: seven days in a row on iPhone, Samsung, Xiaomi and Oppo, with the phone locked and on silent.
- [ ] Prayer times within a minute of an official source in 20 cities.
- [ ] Qibla in three cities with a known bearing.
- [ ] Verse audio in background and on the lock screen. iOS builds have never been compiled yet.
- [ ] Google Play policy declarations for exact alarms and full-screen intent.
- [ ] Upgrade from the previous version keeps all data.

## Not built, by decision

| Screen | Why |
| --- | --- |
| WhatsApp follow-up | Business API is paid |
| Screen-time nudges, verse before opening an app | Needs Apple and Google approval first; screen explains this |
| Auto-silence at the mosque | Needs special permissions and field testing |
| Live maqraa calls and live streams | Need paid infrastructure, supervision and legal review; screen lists reviewed volunteers only |
| Tajweed and pronunciation scoring | Needs a tested on-device model; the app compares words only and says so |
| Scholars' web dashboard | Telegram bot covers the first version |
| Voice gift, sign language, read-the-screen voice mode | Need recorded content or further platform work |
| Adhan recording | Needs a licensed recording; the system notification sound is used for now |
