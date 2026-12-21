# Kabadiya (Flutter + Supabase)

Android and iPhone app for the scrap-trading marketplace "Kabadiya". It is the mobile version of the web
project (Express + MongoDB) and keeps its features, in a green, white and black design.
Made for the Mobile Application Development course: plain `StatefulWidget` + `setState()`,
Supabase (Auth, PostgreSQL, Storage, RLS), `image_picker`, `google_maps_flutter`, `geocoding`, `shared_preferences`.

## What the app does

| Role | Main features |
|---|---|
| Household / Business seller | Register, list scrap (materials, weights, **photos from camera/gallery**, **map pin**), see sealed bids, accept one, track pickup, approve payment, rate the collector, chat, raise dispute, wallet, sales history. Business only: **weekly repeat pickups**. |
| Collector (needs admin approval) | Browse open listings (list + map, material filter), place/change/withdraw a sealed bid, jobs with exact address, "on the way" / "arrived" / enter weights, chat, wallet with **top-up requests** (amount, sender name, transaction ID, payment screenshot) and withdrawals, pickups and ratings. |
| Admin | Approve/reject users, add money to wallets, **approve/reject collector top-ups (see the screenshot)**, **pay withdrawals**, set market rates, resolve disputes (pay seller or cancel), analytics, all listings, all payments, activity log. |
| Everyone | Login, register, **forgot / reset password (6 digit email code)**, notifications, market rates, profile, About / How it works / Contact. |

Navigation: a floating bottom bar (`KbNavBar`, OLX style: dark glass pill with the tabs + a round main-action button with a coloured ring:
**Sell** for sellers, **Top up** for collectors, **Stats** for admin) for the main pages of each role, `Drawer` for the secondary pages,
and a round dark back button on every inner screen.

Opening the app shows the logo for 1.5 seconds. The first time, a 3-slide tutorial explains Kabadiya; after the first
sign-in each user gets a 3-slide tutorial for their role (seller or collector). It can be opened again from the drawer ("App tutorial").

## Setup (once)

1. **Flutter**: `flutter doctor` must show the Android toolchain as OK (it does on this PC).
2. **Supabase project**: create one at https://supabase.com (free).
3. **Database**: Supabase Dashboard -> SQL Editor -> New query -> paste all of `supabase/schema.sql` -> Run.
   It creates tables, relations, Row Level Security policies, the RPC functions (atomic payments), the
   `listing-photos` storage bucket + policies and starter market rates.
   Then run **`supabase/wallet_topup.sql`** the same way (it also contains the dispute fixes) (top-up requests, withdrawals with Easypaisa / JazzCash / bank
   details, the private `topup-proofs` bucket, payment references, table privileges).
4. **Auth settings** (Dashboard -> Authentication):
   - Sign In / Providers -> Email: for easy testing turn **"Confirm email" OFF** (if it stays ON the user must
     click the email link before the first login; the app tells them so).
   - Email Templates -> **Reset Password**: make sure the message contains the code, e.g.
     `Your code is {{ .Token }}` (the app asks for this 6 digit code).
5. **Keys**: Dashboard -> Project Settings -> API. Copy **Project URL** and the **anon / publishable key** into
   `lib/config/app_config.dart`. Never use the `service_role` key in the app.
6. **Google Maps key** (map pin picker and maps): in Google Cloud Console enable **Maps SDK for Android** (billing must be linked),
   create an API key and restrict it to the package `com.example.kabadiaapp` + your SHA-1. Put it in
   `android/local.properties` (this file is git-ignored, so the key never reaches GitHub):
   ```
   MAPS_API_KEY=your-key-here
   ```
   The manifest reads it as `${MAPS_API_KEY}`. Without a key the map area stays blank (everything else works).
7. **First admin**: register normally in the app, then run in the SQL Editor (replace the email):
   ```sql
   alter table profiles disable trigger protect_profile_trg;
   update profiles set role = 'admin', verification_status = 'approved' where email = 'you@example.com';
   alter table profiles enable trigger protect_profile_trg;
   ```
8. Run: `flutter pub get`, then `flutter run` (device/emulator) or `flutter build apk --debug`.

### How to try the whole flow (needs 3 accounts)
1. Register a household seller, a collector and (via SQL above) an admin.
2. Admin: Users -> approve the collector. Collector: Wallet -> **Top up** (amount, sender name, transaction ID, screenshot).
   Admin: drawer -> **Wallet requests** -> open the request, check the screenshot -> Approve (wallet is credited once).
   (Admin can still use Users -> "Add money" for a direct credit.)
3. Seller: New -> pick materials, photos, pin -> Publish.
4. Collector: Browse -> open the listing -> Place a bid.
5. Seller: open the listing -> View bids -> Accept.
6. Collector: Jobs -> on the way -> arrived -> Enter weights.
7. Seller: Wallet -> Approve payment (or Dispute) -> rate the collector.
8. Anyone: Wallet -> **Withdraw** -> choose Easypaisa / JazzCash / Bank, enter the account details. The amount leaves the
   wallet at once; admin -> Wallet requests -> Withdrawals -> **Mark paid** (or Reject = money returns).

## Project structure (what to explain in the viva)

```
lib/
  main.dart                 start: Supabase.initialize + AuthGate (login or role home)
  config/app_config.dart    Supabase URL / anon key / bucket name (the only place for settings)
  theme/app_theme.dart      colours (green, white, black) + ThemeData: pill buttons, round back button, tabs, cards
  utils/format.dart         money(), kg(), dates, material and status names
  models/                   simple classes with fromMap(): app_user, listing, bid, wallet, misc_models
  services/                 one small file per area, all Supabase calls live here
  widgets/                  reusable pieces (state views, cards, dialogs, drawer, photo gallery, form parts)
    kb_nav_bar.dart         the floating bottom bar with the round action button
    kb_ui.dart              new-look blocks: hero cards, tags, section headers, settings rows, bell, pill tabs
  screens/
    auth/                   splash (logo 1.5 s), tutorial (welcome_screen.dart), login, register, forgot + reset password
    seller/                 home (floating bar), dashboard, my listings, new listing, bids, history, schedules
    collector/              home (floating bar), browse (list+map), my bids, place bid, jobs, earnings/ratings
    admin/                  home (floating bar), hub, users, rates, disputes, analytics, listings, payments, activity
    common/                 listing detail, chat, wallet, notifications, profile, rates, info, map picker
supabase/schema.sql         tables + RLS + RPC functions + storage (run once)
supabase/wallet_topup.sql   top-ups, withdrawals, references, private screenshot bucket (run after schema.sql)
docs/ANALYSIS.md            feature comparison of the 3 sources, data model, restored picture features
test/                       unit tests (format, models) and widget tests (login/register validation)
```

## Important design points
- **Security**: the app only has the anon key. Row Level Security decides who can read/write what
  (e.g. a collector can read only their own bid; the exact address is readable only by the seller, the chosen
  collector and admin).
- **Atomic money moves**: accept bid, weigh, payment, withdraw, dispute resolve are Postgres functions
  (`accept_bid`, `submit_weights`, `approve_payout`, `resolve_dispute` ...). Each runs as one transaction,
  and wallet balance = sum of the `wallet_ledger` table.
- **Top-ups**: the collector uploads the payment screenshot to the private bucket `topup-proofs` and calls
  `submit_topup`; the wallet does **not** change. Only `approve_topup` (admin only) credits it: it locks the request row,
  checks it is still pending and writes one ledger row with a unique reference, so it cannot be credited twice.
  A transaction ID can be used only once. The app never writes money tables directly (RLS has no insert/update policy).
- **Pickup payment**: `submit_weights` refuses a total above the collector wallet balance; `do_payout` locks the listing,
  returns the same payment if called again (double tap), and stores a `PAY-xxxxxxxx` reference.
- **Photos**: `image_picker` -> `Supabase Storage` bucket `listing-photos` (path `<user id>/<listing id>/...`),
  rows in `listing_photos`, shown with `Image.network` and a swipe viewer.
- **Weekly pickups**: a business creates a schedule; when the seller opens the app on that weekday the function
  `create_recurring_listings()` creates the listing (no server cron needed). Open listings expire through
  `expire_listings()` which the app calls whenever a list opens.
- **SharedPreferences** only stores the "remember email" text and the "tutorial seen" flags.
- **Phone sizes**: no fixed-size grids; cards sit in rows that grow with their text (`StatGrid`), and the system font
  size is limited to 115 % so big phones with large text keep the layout. Wide screens keep the content readable.

## Install on your phone (APK)
1. Build: `flutter build apk --release` -> `build/app/outputs/flutter-apk/app-release.apk`.
2. Send the APK to the phone (WhatsApp / Drive / USB cable), tap it, allow "Install unknown apps" for that app, install.
3. Open **Kabadiya** (green logo icon), register or log in.
The Supabase URL/key are compiled into the APK, so fill `lib/config/app_config.dart` **before** building.

## Install on an iPhone (iOS 15 or newer, tested target: iOS 26)
The `ios/` folder is ready (name **Kabadiya**, bundle id `com.example.kabadiaapp`, camera and photo permissions,
app icon and launch screen with the logo). An iPhone app can only be built on a **Mac with Xcode**:
1. On the Mac: install Flutter and Xcode, then in the project folder run `flutter pub get`.
2. Google Maps on iOS: create `ios/Flutter/Secrets.xcconfig` (git-ignored) with one line `MAPS_API_KEY=your-key`.
   In Google Cloud enable **Maps SDK for iOS** and allow the key for the iOS bundle id (an Android-only key does not work on iOS).
3. Open `ios/Runner.xcworkspace` in Xcode -> Runner -> Signing & Capabilities -> choose your Apple ID team
   (change the bundle id to something unique if Xcode asks, e.g. `com.yourname.kabadiya`).
4. Connect the iPhone, turn on **Developer Mode** (Settings -> Privacy & Security), then run `flutter run --release`.
   With a free Apple ID the app works for 7 days, then run it again from the Mac.
