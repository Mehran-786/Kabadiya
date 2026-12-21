# Phase 1 - Analysis of the three sources

## Sources
1. **Updated kabadia** (primary): Express 5 + MongoDB, 14 models, roles household / business / collector / admin.
2. **Kabadia** (older full version): same marketplace **plus listing photos (8 per listing, angles) and weekly schedules**.
3. **kabadiya** (extra reference, plain HTML + LocalStorage prototype).

## Feature comparison

| Feature | Updated kabadia | Kabadia (old) | kabadiya | In the Flutter app |
|---|---|---|---|---|
| Register / login, roles, admin approval of collectors + businesses | yes | yes | yes | yes (Supabase Auth + `profiles`) |
| **Forgot / reset password** | no | no | **yes** | **added** (email code via Supabase) |
| Listings with items, weight range, address, map pin | yes | yes | partly | yes (`google_maps_flutter`, `geocoding`) |
| Exact address hidden until bid accepted (approx. pin ~1 km) | yes | yes | no | yes (`listing_locations` + RLS) |
| **Listing photos / gallery** | removed | **yes** | image helper only | **restored** (camera + gallery -> Storage) |
| **Weekly repeat pickups (business)** | removed | **yes** | yes (`schedules`) | **restored** (`schedules`) |
| Sealed bids, best-first, accept bid (atomic) | yes | yes | yes | yes (`place_bid`, `accept_bid`) |
| Pickup steps open > accepted > on_the_way > arrived > weighed > completed | yes | yes | yes (`pickups`) | yes (timeline from `listing_events`) |
| Wallet + ledger, withdraw, admin top-up | yes | yes | yes (`wallets`) | yes (`wallet_ledger`, RPC) |
| Payment approval, one payment per listing | yes | yes | yes | yes (`approve_payout`) |
| Ratings (1-5) | yes | yes | yes | yes (`ratings`, collector average view) |
| Chat after accept | yes | yes | yes | yes (polling every 5 s) |
| Disputes + admin resolve | yes | yes | yes | yes (`resolve_dispute`) |
| Market rates set by admin (history, undo) | yes | yes | yes | yes (`rates`, `current_rates` view) |
| Admin users / approvals / analytics / activity log | yes | yes | yes | yes |
| Listing expiry (24 h, 30 min with no bids) | yes | yes | no | yes (`expire_listings()`) |
| **Notifications** | no | no | **yes** | **added** (`notifications`) |
| **About / How it works / Contact / material categories** | no | no | **yes** | **added** (Info screen, material pictures) |
| Business profile fields (name, type) | yes | yes | yes (+NTN) | yes (name, type) |
| Collector map / nearby listings | API only | API only | page stub | yes (map tab with approx. pins) |
| AI scanner / maps pages | - | - | empty "future phase" | not applicable (stubs only) |
| "AI estimate accuracy" chart | yes | yes | yes | yes, as seller-estimate accuracy (no AI model) |

Not copied on purpose: the web sidebar (replaced by bottom navigation + drawer), the kabadiya UI, its demo seed data,
LocalStorage database, "Data manager" and demo password tools.

## Data model (Supabase / PostgreSQL)

```
auth.users 1---1 profiles (role, verification_status, business fields)
profiles 1---* listings (seller_id) 1---1 listing_locations (exact address, RLS-protected)
                                   1---* listing_items (material, estimate, accepted_rate, final_weight)
                                   1---* listing_photos (Storage path, angle)
                                   1---* listing_events (timeline)
                                   1---* bids (collector_id) 1---* bid_items (rate per material)
                                   1---* messages (chat)
                                   1---1 payments (one per listing) ; 1---1 ratings ; 1---* disputes
profiles 1---* wallet_ledger (balance = sum)       profiles 1---* schedules (weekly template, items as JSON)
profiles 1---* notifications                       activity_log (admin read only)
rates (history; view current_rates = newest per material)
views: public_profiles (names only), collector_ratings (average)
```
14 tables + 3 views. Not created on purpose: a separate `wallets` table (ledger is the truth),
`ai_accuracy` table (computed from `listing_items`), `refresh_tokens` and `counters` (Supabase Auth / identity columns do that).

## Picture features restored
1. Pick photos with the camera or the gallery (`image_picker`) while creating a listing (max 8, each with an angle).
2. Upload to Supabase Storage bucket `listing-photos` and save a row in `listing_photos`.
3. Thumbnail on the listing card, horizontal gallery + full-screen swipe/zoom viewer in listing detail.
4. Seller can add more photos (camera/gallery) or delete a photo while the listing is still open.
5. Android permissions: INTERNET, CAMERA (plus location for maps).
