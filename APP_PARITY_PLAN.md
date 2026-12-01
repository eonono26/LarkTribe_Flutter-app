# LarkTribe Flutter App — Website Parity & Release Plan

Target: `eonono26/LarkTribe_Flutter-app` (`master`)  
Web source of truth: `eonono26/LarkTribe_backend-frontend` (`master`)  
Backend: existing Django API. Do not duplicate business logic or invent catalogue data.

## Product principles

- Native mobile-first interaction; do not embed or copy the website layout.
- Premium editorial fashion art direction, immersive product photography, clear hierarchy, deliberate motion and tactile touch controls.
- Preserve real API-backed data, authentication, permissions, pricing, stock, variants and checkout rules.
- Keep responsive layouts safe on small phones, large phones and tablets; respect system insets and keyboard.
- Every visible control must perform a real action or be clearly unavailable with an explanation.
- Do not ship or announce release readiness until all supported flows pass build, analysis and runtime checks.

## Current Flutter coverage found in repository

- [x] Discover/home feed, campaign banners, video showcase, recommendations and nearby picks
- [x] Departments, categories, age groups, brands and product listing
- [x] Search and recent searches
- [x] Product details, variants, reviews, recommendations, 360/spin and 3D viewer
- [x] Wishlist, cart/bag and checkout
- [x] Login, registration, Google sign-in integration, profile and sign out
- [x] Orders, order detail/tracking, addresses and payment methods
- [x] Notifications, coupon API methods, support ticket submission
- [x] AI virtual try-on and saved try-on result handling
- [x] Personal styling request flow
- [x] FAQ, help, contact, delivery, returns, privacy, terms and about
- [x] Interactive clothing rack and size advisor

## Website parity gaps to close

### Customer storefront
- [x] Dedicated Deals page with live campaigns and sale products (coupon validation remains in checkout)
- [x] Dedicated native Showroom entry with live catalogue and interactive rack (verify all website inspection gestures and add-to-bag parity during device QA)
- [x] Saved AI try-on lookbook, share-link controls and native shared-look viewer (platform app-link association remains to be verified)
- [x] Account coupon wallet with available offers, saved coupons and claim flow (checkout remains the final server-side eligibility check)
- [x] Support centre: create tickets, view ticket history/status and continue conversations through the existing reply API
- [x] Native homepage includes Babies/Kids/Women/Men pillars, product story circles, editorial feature, interactive rail, kids ring and Shop-the-Look groupings using live catalogue data
- [x] Product listing API model now carries GLB/USDZ URLs; interactive 3D preview is available from product cards, quick views, horizontal product rows, editorial racks and the dedicated showroom. Actual preview availability depends on a published GLB asset per product.
- [x] Native location-aware discovery, delivery estimates and order tracking are wired to existing API endpoints (device permission and live-location QA pending)
- [x] Google sign-in, email/password and phone OTP integration are present (provider/device configuration QA pending)
- [x] Saved payment methods, M-Pesa, hosted card checkout, coupon validation and server-total display are wired (end-to-end provider QA pending)

### Vendor workspace
- [x] Vendor application and application status, including store-logo upload
- [x] Vendor authentication and role-gated dashboard using the signed-in account role
- [x] Sales dashboard, order fulfilment, AI pricing suggestions and demand/reorder actions
- [x] Product list, create, edit, delete and multi-photo front/back/other image upload, including category, gender, age-group, SKU and compare-at price fields
- [x] Vendor coupon management with expiry, activation and deletion
- [x] Vendor product editor covers supported category, brand, gender, age-group, SKU, price, compare-at price and front/back/other photo fields (variant CRUD is not exposed by the vendor API; admin manages variants)
- [ ] Device QA for permission, empty, loading, validation and failure states

### Delivery workspace
- [x] Driver authentication through the normal sign-in endpoint and server role check
- [x] Driver dashboard with online/offline state, available/assigned jobs, accept/pickup/en-route/deliver actions and periodic foreground location updates
- [x] Role isolation enforced by the backend endpoints and native role routing
- [ ] Device QA for location permissions, background/resume behaviour and navigation hand-off

### Admin workspace
- [x] Admin authentication and role-gated dashboard
- [x] Overview metrics, AI insights, orders, dispatch assignment and driver account creation
- [x] Product moderation, product editing, product gallery management, size/colour variant CRUD, and catalog-structure media management for categories, departments, brands and age groups
- [x] Coupons, campaigns, showcase videos, users, vendors, support replies/resolution and storefront branding
- [ ] Full admin CRUD parity for every remaining field/media operation and destructive-action confirmations
- [ ] Device QA for permissions, errors and role-isolation

## Delivery sequence

1. Complete the feature/API parity inventory and identify the exact supported backend endpoints for each missing workflow.
2. Finish customer storefront gaps and improve the visual system across every customer screen.
3. Add vendor and driver workspaces with role-aware navigation.
4. Add admin workspace only through authenticated admin permissions; never expose admin actions to customer sessions.
5. Run Flutter format, analyze, tests, Android build and real-device flow checks. Fix all failures before release.
6. Produce a final screen-by-screen checklist and release notes. No production rollout before the checks pass.

## Verification record

- Flutter toolchain expected by repository CI: Flutter 3.47.4, Java 17.
- GitHub Actions run `46618345099` completed successfully on 2026-12-01: `flutter analyze`, regression tests and Android debug APK compilation all passed. A later debug-build attempt hit Maven Central HTTP 429 rate limiting, not a Dart/source error. Per owner preference, CI now runs analysis and tests only; APK/AAB release builds are left to the owner.
- Static inventory and implementation pass performed against both repositories on 2026-12-01.
- New customer, vendor, driver and admin screens use the existing Django API; no catalogue/demo fallback data was introduced.
- Android and iOS display names were corrected from the legacy “Duka” label to “LarkTribe”.
- Regression tests added for coupon parsing, support conversations, account roles and checkout totals.
- CI analysis/build verification: pending latest GitHub Actions runs; earlier run exposed compile errors which are being fixed.
- Real-device visual/interaction verification: pending; required before release readiness.
- Android App Links / Digital Asset Links for shared looks: pending signing-certificate SHA-256 and domain association verification.
- APK/AAB release builds are intentionally left to the repository owner.
- Production deployment / store release: intentionally not performed.
