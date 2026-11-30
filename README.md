# Larktribe — Flutter app

A native mobile client for the Larktribe marketplace (Django backend +
Next.js web storefront). Rebuilt from your original `lib/` with:

- Fields/endpoints aligned to the current backend serializers (catalog,
  cart, orders, wishlist, notifications, AI recommendations/search,
  promotions/coupons, support tickets, delivery tracking).
- A **real native bottom navigation bar** (Home / Shop / Saved / Bag /
  Account) instead of a website-style top nav + drawer.
- Product cards include discount and stock badges, wishlist controls, and
  quick add (or product options when a variant must be chosen).
- Home feed aligned with the storefront: campaign hero, Baby/Kids/Women/Men
  image tiles, New In, shoppable videos, recommendations, and the brand story.
- New Shop tab (departments → categories) and Account tab (profile, orders,
  saved items, notifications, sign out).

## Setup

```bash
flutter pub get
```

The app uses the deployed backend by default:
`https://duka-backend-ag9n.onrender.com` (the app appends `/api`).
For another backend, pass either its root URL or its `/api` URL:

```bash
flutter run --dart-define=API_BASE_URL=https://your-backend.example.com
flutter build apk --release
```

Notes:
- The default deployed HTTPS backend works for APK builds; Android internet
  access is enabled in the app manifest.
- For a local backend on a physical device, use your machine's LAN IP.
- iOS Simulator can use `http://localhost:8000`.
- Social login (`socialLogin`) is wired in `api_service.dart` but the
  Google/Apple sign-in buttons in `login_screen.dart` are left as TODOs —
  add `google_sign_in` / `sign_in_with_apple` when you're ready to enable
  those buttons.

## Structure

```
lib/
  main.dart                 # app entry, MaterialApp -> MainShell
  theme/app_theme.dart       # colors, typography, component themes
  models/models.dart         # DTOs matching backend serializers
  services/
    api_service.dart         # all REST calls
    cart_provider.dart        # cart state (Provider)
  screens/
    main_shell.dart           # bottom nav shell (5 tabs)
    home_screen.dart          # Home tab
    categories_screen.dart    # Shop tab
    wishlist_screen.dart      # Saved tab (+ pushed route)
    cart_screen.dart          # Bag tab (+ pushed route)
    account_screen.dart       # Account tab
    product_list_screen.dart  # generic dept/category/brand grid
    product_detail_screen.dart
    search_screen.dart
    checkout_screen.dart
    login_screen.dart / register_screen.dart
    orders_screen.dart / order_detail_screen.dart
    notifications_screen.dart
  widgets/
    product_card.dart, product_row.dart, wishlist_button.dart,
    review_form.dart, chatbot_sheet.dart
```


Running flutter app release

Apk release

flutter clean
flutter pub get
flutter build apk --release

dart run flutter_launcher_icons
aab release

flutter clean
flutter pub get
flutter build appbundle --release


dart run flutter_launcher_icons
