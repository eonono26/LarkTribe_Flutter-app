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
- [ ] Account coupon wallet and claim/redeem journey exposed as a complete screen
- [ ] Support centre: create ticket, view ticket history/status and continue a conversation where the API supports it
- [ ] Verify every homepage editorial section has a native equivalent or an intentional mobile-native equivalent
- [ ] Verify delivery estimates, location-aware discovery and delivery tracking parity
- [ ] Verify Google sign-in and all authentication recovery/validation states
- [ ] Verify payment methods, M-Pesa/card flows, coupon validation and first-order discount against server totals

### Vendor workspace
- [ ] Vendor application and status
- [ ] Vendor authentication and role-gated dashboard
- [ ] Sales insights and order management
- [ ] Product list, create, edit and media upload
- [ ] Vendor promotions
- [ ] Permission, empty, loading, validation and failure states

### Delivery workspace
- [ ] Driver authentication
- [ ] Assigned delivery dashboard, dispatch details, status updates and location/tracking actions supported by the backend
- [ ] Role isolation and secure session handling

### Admin workspace
- [ ] Admin authentication and role-gated dashboard
- [ ] Insights, orders and dispatch
- [ ] Products and media, categories, departments, brands and age groups
- [ ] Promotions, users, vendors, support and branding
- [ ] Destructive-action confirmation, audit-friendly feedback and permission checks

## Delivery sequence

1. Complete the feature/API parity inventory and identify the exact supported backend endpoints for each missing workflow.
2. Finish customer storefront gaps and improve the visual system across every customer screen.
3. Add vendor and driver workspaces with role-aware navigation.
4. Add admin workspace only through authenticated admin permissions; never expose admin actions to customer sessions.
5. Run Flutter format, analyze, tests, Android build and real-device flow checks. Fix all failures before release.
6. Produce a final screen-by-screen checklist and release notes. No production rollout before the checks pass.

## Verification record

- Flutter toolchain expected by repository CI: Flutter 3.47.4, Java 17.
- Initial static inventory performed against both repositories on 2026-12-01.
- Runtime/build verification: pending.
- Production deployment / store release: intentionally not performed.
