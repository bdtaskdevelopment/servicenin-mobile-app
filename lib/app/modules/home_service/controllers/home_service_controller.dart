import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/helpers/location_helper.dart';
import '../../../core/helpers/snack_helper.dart';
import '../../../core/helpers/sslcommerz_helper.dart';
import '../../../core/mixins/live_refresh_mixin.dart';
import '../../../core/utils/utils.dart';
import '../../../core/services/home_service_socket_service.dart';
import '../../../data/models/response/service_response.dart';
import '../../../data/models/sn_place.dart';
import '../../../data/repositories/service.repo.dart';
import '../../../data/services/geo_search.service.dart';
import '../../../data/services/settings.service.dart';
import '../../../data/services/storage.service.dart';
import '../../../routes/app_pages.dart';
import '../views/widgets/important_notes_dialog.dart';
import '../views/widgets/payment_choice_sheet.dart';

/// Icon for a service category, chosen from its (English) name.
IconData hsCatIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('ac')) return Icons.ac_unit_rounded;
  if (n.contains('clean')) return Icons.cleaning_services_rounded;
  if (n.contains('plumb')) return Icons.plumbing_rounded;
  if (n.contains('electric')) return Icons.lightbulb_outline_rounded;
  if (n.contains('appliance') || n.contains('repair'))
    return Icons.bolt_rounded;
  if (n.contains('pest')) return Icons.shield_outlined;
  if (n.contains('paint')) return Icons.format_paint_rounded;
  if (n.contains('shift') || n.contains('move')) {
    return Icons.local_shipping_outlined;
  }
  if (n.contains('carpentr')) return Icons.handyman_rounded;
  if (n.contains('salon')) return Icons.content_cut_rounded;
  if (n.contains('car wash')) return Icons.local_car_wash_rounded;
  return Icons.home_repair_service_outlined;
}

/// Accent color paired with [hsCatIcon] (same keyword order, so a category
/// always gets a matching icon+color pair) — used to tint category/service
/// tiles on the dashboard instead of the same flat teal on every one.
Color hsCatColor(String name) {
  final n = name.toLowerCase();
  if (n.contains('ac')) return const Color(0xFF0EA5E9);
  if (n.contains('clean')) return const Color(0xFFEC4899);
  if (n.contains('plumb')) return const Color(0xFFF59E0B);
  if (n.contains('electric')) return const Color(0xFF8B5CF6);
  if (n.contains('appliance') || n.contains('repair')) {
    return const Color(0xFF6366F1);
  }
  if (n.contains('pest')) return const Color(0xFF16A34A);
  if (n.contains('paint')) return const Color(0xFFEF4444);
  if (n.contains('shift') || n.contains('move')) return const Color(0xFF0891B2);
  if (n.contains('carpentr')) return const Color(0xFFF97316);
  if (n.contains('salon')) return const Color(0xFFD946EF);
  if (n.contains('car wash')) return const Color(0xFF06B6D4);
  return const Color(0xFF0E9F8E);
}

class HsCategory {
  const HsCategory(this.name, this.en, this.icon,
      {this.id = '', this.imageUrl = ''});
  final String name; // display label (Bangla if available)
  final String en; // English name (list title)
  final IconData icon;
  final String id;

  /// Admin-uploaded image (full URL or server-relative path) — shown in
  /// place of [icon] when non-empty.
  final String imageUrl;

  factory HsCategory.fromApi(ServiceCategory c) => HsCategory(
        c.displayName, // Bangla in bn, English in en
        c.name,
        hsCatIcon(c.name),
        id: c.id,
        imageUrl: c.iconUrl,
      );
}

class HsService {
  const HsService(this.name, this.desc, this.price, this.icon,
      {this.id = '',
      this.imageUrl = '',
      this.originalPrice,
      this.color = const Color(0xFF0E9F8E)});
  final String name;
  final String desc;
  final String price; // what the customer pays
  final String?
      originalPrice; // list price, shown struck through when discounted
  final IconData icon;
  final String id; // category id (popular items are categories)

  /// Admin-uploaded category image — shown in place of [icon] when
  /// non-empty. Was dropped by fromApi before, so "Popular this week" cards
  /// always fell back to the generic icon even when the category had one.
  final String imageUrl;

  /// Paired with [icon] via [hsCatColor] (same keyword match on the
  /// ENGLISH category name — [name] above may already be Bangla, which the
  /// keyword list doesn't match) — tints this card's icon tile instead of
  /// every "Popular this week" card using the same flat teal.
  final Color color;

  factory HsService.fromApi(ServiceCategory c) => HsService(
        c.displayName, // Bangla in bn, English in en
        // c.description may be rich-text HTML (the admin panel's Quill
        // editor) — stripped to plain text here since this card's
        // subtitle is a compact, single-line preview, not the dedicated
        // category detail screen (which renders it as real formatting
        // via RichHtmlText instead — see hs_service_list_view.dart).
        c.description.isNotEmpty
            ? stripHtmlTags(c.description)
            : '${c.bookingCount} booked this week',
        c.priceLabel,
        hsCatIcon(c.name),
        id: c.id,
        imageUrl: c.iconUrl,
        originalPrice: c.originalPriceLabel,
        color: hsCatColor(c.name),
      );
}

class HsServiceItem {
  const HsServiceItem({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.bnName,
    required this.duration,
    required this.desc,
    required this.price,
    required this.category,
    this.originalPrice,
    this.icon = Icons.home_repair_service_outlined,
    this.variants = const [],
    this.variantId,
    this.imageUrl = '',
    this.importantNotes = '',
  });

  final String id;
  final String categoryId;
  final String name;
  final String bnName;
  final String duration;
  final String desc;

  /// What the customer pays for this line (the discount when one applies).
  final int price;

  /// The list price, only set when [price] is a discount off it.
  final int? originalPrice;
  final String category;
  final IconData icon;

  /// Admin-uploaded image (full URL or server-relative path) — shown in
  /// place of [icon] when non-empty.
  final String imageUrl;

  /// Further priced choices (e.g. AC capacity) — see [SubService.variants].
  /// Empty means this item adds straight to the cart at [price].
  final List<SubServiceVariant> variants;

  /// Set on a CART-LINE copy (see [HomeServiceController.add]) once a
  /// variant has been chosen for this sub-service — null for a catalog item
  /// or a plain (no-variant) cart line. [id] always stays the real
  /// sub-service id; this is what tells the cart/booking-submission code a
  /// specific [SubServiceVariant] was picked.
  final String? variantId;

  /// Admin-authored rich HTML shown as a notice before this item is added to
  /// the cart — see [SubService.importantNotes]. Empty means no notice.
  final String importantNotes;

  bool get hasVariants => variants.isNotEmpty;

  /// The cheapest payable price across variants, else the plain [price] —
  /// what a summary row advertises as "From".
  int get fromPrice => hasVariants
      ? variants.map((v) => v.effective).reduce((a, b) => a < b ? a : b)
      : price;

  /// The list price of whichever option [fromPrice] comes from, only when
  /// that option is discounted — so the summary row can strike it through.
  int? get fromOriginalPrice {
    if (!hasVariants) return originalPrice;
    final cheapest =
        variants.reduce((a, b) => a.effective <= b.effective ? a : b);
    return cheapest.discountPrice != null ? cheapest.price : null;
  }

  /// Bangla name in bn, English name in en.
  String get displayName {
    final isBn = Get.locale?.languageCode == 'bn';
    return isBn && bnName.isNotEmpty ? bnName : name;
  }

  factory HsServiceItem.fromApi(SubService s, {String categoryName = ''}) =>
      HsServiceItem(
        id: s.id,
        categoryId: s.categoryId,
        name: s.name,
        bnName: s.nameBn,
        duration: s.durationLabel,
        desc: s.description,
        price: s.effective,
        originalPrice: s.discountPrice != null ? s.price : null,
        category: categoryName,
        variants: s.variants,
        imageUrl: s.iconUrl,
        importantNotes: s.importantNotes,
      );
}

enum HsListMode { category, all, search }

class HomeServiceController extends GetxController with LiveRefreshMixin {
  ServiceRepository get _repo => Get.find<ServiceRepository>();

  // ── Live refresh (LiveRefreshMixin) ─────────────────────────────────
  // A booking status change (from the provider/admin) writes a notification
  // on `user:<id>`; when it's for the booking currently open, re-pull it so
  // the details/tracking page updates without a pull-to-refresh.
  @override
  Set<String> get liveRefreshTypes => {'service_booking', 'booking'};
  @override
  String get liveRefreshId => orderBooking?.id ?? '';
  @override
  Future<void> onLiveRefresh() => refreshOrder();

  /// Deep-link entry: the notification router has already navigated to
  /// HS_DETAILS; fetch the booking fresh (it isn't in memory) and populate
  /// the fields the detail view reads.
  Future<void> loadBookingById(String id) async {
    if (id.isEmpty) return;
    await _loadTrack(id);
  }

  /// Deep-link entry for a "Payment due" notification (job completed with a
  /// balance owed): load the booking, then show the Cash/Online chooser so the
  /// customer picks how to settle. Falls back to just the details page when
  /// nothing is owed.
  Future<void> openBookingForPayment(String id) async {
    if (id.isEmpty) return;
    await _loadTrack(id);
    await promptPaymentChoice(id, outstanding: paymentSummary?.outstanding);
  }

  /// Shows the attractive Cash/Online payment popup. Driven by:
  ///  * the live `payment_prompt` WS event (provider just completed the job), and
  ///  * a tapped "Payment due" notification (via openBookingForPayment).
  ///
  /// [outstanding] lets the live event render instantly from its payload; the
  /// authoritative figure is still re-checked from the ledger before paying.
  Future<void> promptPaymentChoice(String id, {double? outstanding}) async {
    if (id.isEmpty || PaymentChoiceSheet.isOpen || isPayingOnline) return;
    // Use the payload figure for an instant popup; fall back to a fetch.
    double amount = outstanding ?? 0;
    if (amount <= 0) {
      try {
        paymentSummary = await _repo.fetchPaymentSummary(id);
      } catch (_) {}
      amount = paymentSummary?.outstanding ?? 0;
    }
    if (amount <= 0.005) return; // nothing owed — no popup
    // Need the assigned provider's employment type to decide whether Cash
    // is even offered (see showCash below) — openBookingForPayment already
    // loads the booking first, but the live WS event calls straight in, so
    // make sure trackedBooking actually matches this id before reading it.
    if (trackedBooking?.id != id) {
      await _loadTrack(id);
    }
    // A third-party provider isn't the company's own staff, so they don't
    // collect cash on its behalf — hide Cash for exactly that assignment.
    // Defaults to shown when the provider/employment type isn't known yet,
    // so a load hiccup never silently blocks a legitimate cash payment.
    final showCash = trackedBooking?.provider?.isThirdParty != true;
    await PaymentChoiceSheet.show(
      amount: amount,
      showCash: showCash,
      onOnline: () => choosePayOnline(id),
      onCash: () => choosePayCash(id),
    );
  }

  /// Customer picked "Pay Online": record the choice (best-effort), make sure
  /// the booking + ledger are loaded, then launch the gateway.
  Future<void> choosePayOnline(String id) async {
    try {
      await _repo.setPaymentIntent(id, 'online');
    } catch (_) {}
    if (trackedBooking?.id != id || paymentSummary == null) {
      await _loadTrack(id);
    }
    await payOutstandingOnline();
  }

  /// Customer picked "Pay Cash": record the choice so the provider is told to
  /// collect, then reassure the customer. The actual payment is recorded by
  /// the provider; the customer is notified when that happens.
  Future<void> choosePayCash(String id) async {
    double amount = paymentSummary?.outstanding ?? 0;
    try {
      await _repo.setPaymentIntent(id, 'cash');
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
      return;
    }
    if (amount <= 0) {
      try {
        paymentSummary = await _repo.fetchPaymentSummary(id);
        amount = paymentSummary?.outstanding ?? 0;
      } catch (_) {}
    }
    await showCashPendingDialog(amount);
  }

  /// Called when a `payment_recorded` WS event (or a "payment received"
  /// notification) tells us the provider confirmed a cash payment — refresh
  /// the open booking and celebrate.
  Future<void> onPaymentRecorded(String id, {bool fullyPaid = false}) async {
    if (id.isNotEmpty && (trackedBooking?.id == id || lastBooking?.id == id)) {
      await refreshOrder();
    }
    await showPaymentSuccessDialog(
      title: 'Payment confirmed'.tr,
      message: fullyPaid
          ? 'Your provider confirmed your cash payment. Your booking is fully paid — thank you!'
              .tr
          : 'Your provider confirmed your cash payment. Thank you!'.tr,
    );
    // Payment just completed → surface the review prompt on the dashboard.
    await _queueReviewPromptFor(id);
  }

  // ── Dashboard "please review" prompts ────────────────────────────────
  //
  // When a booking is completed AND fully paid (the provider recorded the
  // cash, or the customer paid online), a review prompt is queued and shown
  // on the home-service dashboard. It persists across app launches until the
  // customer reviews or dismisses (crosses) it. Each entry carries just enough
  // to render the card: {id, provider, service, invoice}.
  static const _pendingReviewKey = 'hs_pending_reviews';
  List<Map<String, dynamic>> pendingReviews = [];

  void _loadPendingReviews() {
    try {
      final raw = StorageService.read(_pendingReviewKey);
      if (raw is String && raw.isNotEmpty) {
        pendingReviews = (json.decode(raw) as List)
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
      }
    } catch (_) {
      pendingReviews = [];
    }
    update();
  }

  Future<void> _savePendingReviews() async =>
      StorageService.save(_pendingReviewKey, json.encode(pendingReviews));

  /// Fetch the just-paid booking and, if it's completed + fully paid and not
  /// already reviewed, queue a dashboard review prompt for it.
  Future<void> _queueReviewPromptFor(String id) async {
    if (id.isEmpty) return;
    if (pendingReviews.any((e) => e['id'] == id)) return;
    try {
      final b = await _repo.fetchBooking(id);
      if (b.status.toLowerCase() != 'completed' || !b.fullyPaid) return;
      // Don't prompt for a booking the customer already reviewed.
      final existing = await _repo.fetchMyReview(id);
      if (existing != null) return;
      pendingReviews.insert(0, {
        'id': b.id,
        'provider': b.provider?.displayName ?? '',
        'service': b.servicesSummary,
        'invoice': b.invoiceNo,
      });
      await _savePendingReviews();
      update();
    } catch (_) {
      // Best-effort — never let a prompt failure disrupt the payment flow.
    }
  }

  /// Customer tapped the prompt's "Rate now" → load the booking and open the
  /// rating screen. The prompt is cleared once the review is submitted.
  Future<void> reviewFromPrompt(String id) async {
    if (id.isEmpty) return;
    await _loadTrack(id); // sets trackedBooking + paymentSummary → canReview
    rateService();
  }

  /// Customer crossed (X) the prompt — stop showing it for this booking.
  Future<void> dismissReviewPrompt(String id) async {
    pendingReviews.removeWhere((e) => e['id'] == id);
    await _savePendingReviews();
    update();
  }

  Future<void> _clearReviewPrompt(String id) async {
    if (pendingReviews.any((e) => e['id'] == id)) {
      pendingReviews.removeWhere((e) => e['id'] == id);
      await _savePendingReviews();
      update();
    }
  }

  // ── Catalog ─────────────────────────────────────────────────────────
  List<HsCategory> categories = [];
  List<HsService> popular = [];
  bool loadingCategories = false;
  bool loadingPopular = false;

  /// Instant local filter over [categories] for the always-visible search
  /// bar on the Home Service landing page.
  String categoryFilterQuery = '';
  void onCategoryFilterChanged(String v) {
    categoryFilterQuery = v;
    update();
  }

  List<HsCategory> get filteredCategories {
    final q = categoryFilterQuery.trim().toLowerCase();
    if (q.isEmpty) return categories;
    return categories
        .where((c) =>
            c.en.toLowerCase().contains(q) || c.name.toLowerCase().contains(q))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    // If the customer types over a GPS/search-picked address by hand, the
    // coordinates no longer match what's on screen — drop them so the
    // booking sends the free-typed address with no (now-wrong) lat/lng
    // rather than silently mismatched ones. Set order in
    // _initDefaultAddress/setServiceAddress (address before addressCtrl.text)
    // means this listener sees text == address right after either of those
    // and correctly skips clearing.
    addressCtrl.addListener(() {
      if (addressCtrl.text != address) {
        addressLat = null;
        addressLng = null;
      }
    });
    _initDefaultAddress();
    fetchCategories();
    fetchPopular();
    _loadPendingReviews();
    startLiveRefresh();
    // Deep-link entry from the Home tab's category shortcut tiles: they
    // navigate straight to HOME_SERVICE_LIST with the category pre-picked,
    // so select it without the extra Get.toNamed openCategory() would
    // otherwise fire (we're already on that route).
    final args = Get.arguments;
    if (args is Map && (args['categoryId'] as String?)?.isNotEmpty == true) {
      final name = args['categoryName'] as String? ?? '';
      _selectCategoryState(HsCategory(name, name, hsCatIcon(name),
          id: args['categoryId'] as String));
    }
  }

  Future<void> fetchCategories() async {
    loadingCategories = true;
    update();
    try {
      final list = await _repo.fetchCategories();
      categories = list.map(HsCategory.fromApi).toList();
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingCategories = false;
      update();
    }
  }

  Future<void> fetchPopular() async {
    loadingPopular = true;
    update();
    try {
      final list = await _repo.fetchPopular();
      popular = list.map(HsService.fromApi).toList();
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingPopular = false;
      update();
    }
  }

  // ── Service list (category / search) ────────────────────────────────
  HsListMode mode = HsListMode.category;
  HsCategory? selectedCat;
  String selectedCategory = '';
  List<HsServiceItem> subServices = [];
  bool loadingSub = false;

  String query = '';
  List<HsServiceItem> searchItems = [];
  bool searching = false;

  /// Instant, local (no network round-trip) filter over the CURRENTLY loaded
  /// [subServices] by name — the always-visible search bar on the
  /// category/sub-category list page. Separate from [query]/[_search], which
  /// is the global cross-category search reached via [openSearch].
  String subFilterQuery = '';
  void onSubFilterChanged(String v) {
    subFilterQuery = v;
    update();
  }

  String get listTitle => switch (mode) {
        HsListMode.search => 'Search services',
        HsListMode.all => 'All services',
        HsListMode.category =>
          selectedCategory.isEmpty ? 'Services' : selectedCategory,
      };

  List<HsServiceItem> get visibleServices {
    if (mode == HsListMode.search) return searchItems;
    final q = subFilterQuery.trim().toLowerCase();
    if (q.isEmpty) return subServices;
    return subServices
        .where((s) =>
            s.name.toLowerCase().contains(q) ||
            s.bnName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _loadSubServices(HsCategory c) async {
    loadingSub = true;
    subServices = [];
    update();
    try {
      final list = await _repo.fetchSubServices(c.id);
      subServices = list
          .map((s) => HsServiceItem.fromApi(s, categoryName: c.en))
          .toList();
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingSub = false;
      update();
    }
  }

  // ── Category Description / Terms & Conditions / FAQs ─────────────────
  //
  // Shown below the sub-service list, in that exact order, on the
  // category's list page (HsServiceListView). Fetched separately from the
  // sub-service list itself since FAQs is a has-many relation only the
  // single-category detail endpoint preloads.
  String categoryDescription = '';
  String categoryTerms = '';
  List<ServiceCategoryFaq> categoryFaqs = [];
  bool loadingCategoryDetail = false;

  Future<void> _loadCategoryDetail(String categoryId) async {
    categoryDescription = '';
    categoryTerms = '';
    categoryFaqs = [];
    if (categoryId.isEmpty) {
      update();
      return;
    }
    loadingCategoryDetail = true;
    update();
    try {
      final d = await _repo.fetchCategoryDetail(categoryId);
      categoryDescription = d.description;
      categoryTerms = d.termsConditions;
      categoryFaqs = d.faqs;
    } catch (_) {
      // Best-effort — the sub-service list above already loaded on its own;
      // a failure here just means this category has no extra info to show.
    } finally {
      loadingCategoryDetail = false;
      update();
    }
  }

  void onQueryChanged(String v) {
    query = v;
    update();
    _search();
  }

  Future<void> _search() async {
    final q = query.trim();
    if (q.isEmpty) {
      searchItems = [];
      update();
      return;
    }
    searching = true;
    update();
    try {
      final res = await _repo.search(q);
      // Map category names so the sub-service rows show a category label.
      final catName = {for (final c in res.categories) c.id: c.name};
      searchItems = res.subServices
          .map((s) => HsServiceItem.fromApi(s,
              categoryName: catName[s.categoryId] ?? ''))
          .toList();
    } catch (_) {
    } finally {
      searching = false;
      update();
    }
  }

  // ── Cart (keyed by sub_service id, or "subServiceId::variantId" once a
  // variant — e.g. AC capacity — has been picked, so the same sub-service can
  // sit in the cart multiple times at different variant prices) ───────────
  final Map<String, int> _cart = {};
  final Map<String, HsServiceItem> _byId = {};

  String _cartKey(HsServiceItem s) =>
      s.variantId == null ? s.id : '${s.id}::${s.variantId}';

  int qtyOf(HsServiceItem s) => _cart[_cartKey(s)] ?? 0;

  /// Adds [s] to the cart. Pass [variant] (one of `s.variants`) once the
  /// customer has picked one — the cart line then shows "name (variant)" and
  /// charges the variant's own price instead of `s.price`.
  /// The cart-line item for [s] once [variant] is picked (or [s] itself when
  /// there's no variant) — same composed "name (variant)" + variant price
  /// used by [add], exposed so the list view can look up [qtyOf] for one
  /// specific variant row (e.g. in an inline accordion) without duplicating
  /// this composition.
  HsServiceItem lineFor(HsServiceItem s, SubServiceVariant? variant) {
    if (variant == null) return s;
    return HsServiceItem(
      id: s.id,
      categoryId: s.categoryId,
      name: '${s.name} (${variant.name})',
      bnName:
          '${s.bnName.isEmpty ? s.name : s.bnName} (${variant.nameBn.isEmpty ? variant.name : variant.nameBn})',
      duration: s.duration,
      desc: s.desc,
      price: variant.effective,
      originalPrice: variant.discountPrice != null ? variant.price : null,
      category: s.category,
      icon: s.icon,
      imageUrl: s.imageUrl,
      variantId: variant.id,
      importantNotes: s.importantNotes,
    );
  }

  void add(HsServiceItem s, {SubServiceVariant? variant}) {
    final line = lineFor(s, variant);
    final key = _cartKey(line);
    _byId[key] = line;
    _cart[key] = (_cart[key] ?? 0) + 1;
    _paidPayment = null; // cart (amount) changed → any prior payment is stale
    update();
  }

  void dec(HsServiceItem s) {
    final key = _cartKey(s);
    final q = (_cart[key] ?? 0) - 1;
    if (q <= 0) {
      _cart.remove(key);
    } else {
      _cart[key] = q;
    }
    _paidPayment = null; // cart (amount) changed → any prior payment is stale
    update();
  }

  /// Remove a service from the cart entirely (the delete button on the confirm
  /// page). If nothing is left, returns to the previous screen.
  void removeItem(HsServiceItem s) {
    _cart.remove(_cartKey(s));
    _paidPayment = null; // cart (amount) changed → any prior payment is stale
    update();
    if (_cart.isEmpty) {
      SnackHelper.error('কার্টে কোনো সার্ভিস নেই', title: _moduleTitle);
      Get.back(closeOverlays: true);
    }
  }

  int get totalItems => _cart.values.fold(0, (a, b) => a + b);

  int get totalPrice {
    var total = 0;
    _cart.forEach((id, qty) {
      total += (_byId[id]?.price ?? 0) * qty;
    });
    return total;
  }

  List<HsServiceItem> get cartItems =>
      _cart.keys.map((id) => _byId[id]).whereType<HsServiceItem>().toList();

  // ── Address / schedule / slots / payment ────────────────────────────
  final TextEditingController addressCtrl = TextEditingController();
  final TextEditingController notesCtrl = TextEditingController();
  String address = '';
  double? addressLat;
  double? addressLng;
  bool loadingAddress = false;

  /// Defaults the service address to the device's current GPS position,
  /// reverse-geocoded to a readable address — same pattern the ambulance
  /// module uses for its pickup field. Silently does nothing if location is
  /// unavailable/denied; the user can still search or type one manually.
  Future<void> _initDefaultAddress() async {
    loadingAddress = true;
    update();
    try {
      final pos = await LocationService.getCurrentPosition();
      if (pos == null) return;
      addressLat = pos.latitude;
      addressLng = pos.longitude;
      final resolved = await GeoSearchService.instance
          .reverse(LatLng(pos.latitude, pos.longitude));
      if (resolved != null && resolved.isNotEmpty) {
        address = resolved;
        addressCtrl.text = address;
      }
    } finally {
      loadingAddress = false;
      update();
    }
  }

  /// Sets the service address from a Google Places search result.
  void setServiceAddress(SnPlace place) {
    address = place.address.isNotEmpty ? place.address : place.label;
    addressCtrl.text = address;
    addressLat = place.point.latitude;
    addressLng = place.point.longitude;
    update();
  }

  List<ServiceScheduleDate> _dates = [];
  int selectedBookingDate = 0;
  bool loadingDates = false;
  List<ServiceScheduleDate> get scheduleDates => _dates;
  ServiceScheduleDate? get _selectedDate =>
      selectedBookingDate < _dates.length ? _dates[selectedBookingDate] : null;

  void selectBookingDate(int i) {
    selectedBookingDate = i;
    update();
  }

  List<ServiceTimeSlot> slots = [];
  String selectedSlotKey = '';
  bool loadingSlots = false;

  void selectSlot(String key) {
    selectedSlotKey = key;
    update();
  }

  List<ServicePaymentMethod> methods = [];
  String selectedMethodKey = '';
  bool loadingMethods = false;

  /// Only enabled gateways — disabled ones are never shown.
  List<ServicePaymentMethod> get enabledMethods =>
      methods.where((m) => m.enabled).toList();

  void selectMethod(String key) {
    selectedMethodKey = key;
    update();
  }

  // ── Booking summary getters (used by placed / details) ──────────────
  /// Cart summary captured at booking time (the API response may omit items),
  /// so the success page can still show `service ×count`.
  String lastCartSummary = '';

  String get bookingSummary {
    final b = lastBooking;
    // servicesLabel lists every distinct line (e.g. "AC Jet Wash (1 Ton),
    // AC Jet Wash (1.5 Ton)") — collapsing to "${b.title} ×N" here used to
    // mislabel a mixed cart as N units of just the first/primary item.
    if (b != null && b.items.isNotEmpty) return b.servicesLabel;
    if (lastCartSummary.isNotEmpty) return lastCartSummary;
    if (cartItems.isEmpty) return 'Service';
    return cartItems.map((s) => '${s.displayName} ×${qtyOf(s)}').join(', ');
  }

  String get whenSummary {
    final b = lastBooking;
    if (b != null && b.whenLabel.isNotEmpty) return b.whenLabel;
    final d = _selectedDate;
    final slot = slots.firstWhereOrNull((s) => s.key == selectedSlotKey);
    return [d?.label ?? '', slot?.label ?? '']
        .where((s) => s.isNotEmpty)
        .join(' · ');
  }

  int get subtotalAmount => lastBooking?.subtotal ?? totalPrice;
  int get vat => lastBooking?.vatAmount ?? cartVat;
  int get totalPaid => lastBooking?.amount ?? cartPayable;
  String get bookingId => lastBooking?.invoiceNo ?? '—';

  // VAT applied to the live cart. The rate comes from /api/v1/settings
  // (`services_vat_enabled` / `services_vat_rate`) and matches what the backend
  // adds on /services/book, so the charged amount is never short. Falls back to
  // 5% until settings load.
  double get _vatFraction => Get.isRegistered<SettingsService>()
      ? SettingsService.to.vatFraction
      : 0.05;
  String get vatPercentLabel => Get.isRegistered<SettingsService>()
      ? SettingsService.to.vatPercentLabel
      : '5';
  bool get vatApplies => _vatFraction > 0;
  int get cartVat => (totalPrice * _vatFraction).round();
  int get cartPayable => totalPrice + cartVat;

  // Assigned provider — sourced from the tracked/last booking's own
  // `provider` object (ServiceBookingProvider), which the booking-detail
  // and jobs endpoints have carried for a while now.
  ServiceBookingProvider? get _provider =>
      (trackedBooking ?? lastBooking)?.provider;
  bool get hasProvider => _provider != null;

  /// The booking whose lifecycle drives contact affordances.
  ServiceBooking? get _activeBooking => trackedBooking ?? lastBooking;

  /// The provider's identity (name, rating, photo) is shown as soon as a
  /// provider is assigned to the booking. Chat, however, stays gated on the
  /// provider actually ACCEPTING (see [chatAvailable]).
  bool get showProviderProfile => hasProvider;

  /// Whether the in-app chat is currently open (provider accepted, job not yet
  /// finished & paid).
  bool get chatAvailable => _activeBooking?.chatOpen ?? false;

  /// A customer may review their provider only once the job is completed AND
  /// fully paid — selecting a gateway and cancelling must not unlock the
  /// review (the backend enforces the same rule). [completedButUnpaid] drives
  /// a "pay first" hint in place of the Rate button.
  bool get canReview {
    final b = _activeBooking;
    return b != null && b.status.toLowerCase() == 'completed' && b.fullyPaid;
  }

  bool get completedButUnpaid {
    final b = _activeBooking;
    return b != null && b.status.toLowerCase() == 'completed' && !b.fullyPaid;
  }

  /// The provider's phone / call button is shown while a provider is assigned,
  /// and is withdrawn once the invoice is fully paid (the provider's name &
  /// rating stay visible — only the phone action goes away).
  bool get providerCallAvailable =>
      hasProvider &&
      techPhone.isNotEmpty &&
      !(_activeBooking?.fullyPaid ?? false);

  /// Human-readable reason chat is unavailable — surfaced when the citizen
  /// taps a disabled chat action.
  String get chatUnavailableReason {
    final b = _activeBooking;
    if (b == null || !hasProvider) {
      return 'Chat opens once a provider is assigned and accepts.'.tr;
    }
    if (!b.providerAccepted) {
      return 'Chat opens once the provider accepts your booking.'.tr;
    }
    return 'This booking is complete — chat is now closed.'.tr;
  }

  String get techName => _provider?.displayName ?? 'Service provider';
  String get techInitials => _provider?.initials ?? 'SP';
  String get techRating => _provider?.ratingLabel ?? '—';
  // Empty when the provider has no completed jobs yet, so the UI can hide the
  // "0 jobs" label entirely.
  String get techJobs =>
      (_provider?.totalJobs ?? 0) > 0 ? '${_provider!.totalJobs} jobs' : '';
  String get techPhotoUrl =>
      (_provider?.photoUrl.isNotEmpty ?? false) ? _provider!.photoUrl : '';
  String get techPhone => _provider?.phone ?? '';

  // ── Booking ─────────────────────────────────────────────────────────
  ServiceBooking? lastBooking;
  bool placing = false;

  /// A successful SSLCommerz payment captured for the current cart. If the
  /// booking POST fails after payment, a retry reuses this instead of opening
  /// the gateway again — so the same transaction is never charged twice.
  /// Cleared when the cart changes or a booking succeeds.
  SslcResult? _paidPayment;

  // ── Track (booking detail + timeline) ───────────────────────────────
  ServiceBooking? trackedBooking;
  List<ServiceTimelineEntry> timeline = [];
  bool loadingTrack = false;

  // The user's location + how far the assigned provider is (computed from the
  // booking's provider_lat/lng on the tracking screen).
  double? userLat;
  double? userLng;
  double? providerDistanceKm;

  bool get hasUserLocation => userLat != null && userLng != null;

  /// "1.8 Km" label for the technician's distance, or '' when not
  /// computable. Bare value + unit — callers wrap it with their own
  /// locale-ordered prefix/suffix (see hs_tracking_view.dart).
  String get providerDistanceLabel => providerDistanceKm == null
      ? ''
      : '${providerDistanceKm!.toStringAsFixed(1)} Km';

  // ── My bookings ─────────────────────────────────────────────────────
  List<ServiceBooking> myBookings = [];
  bool loadingMyBookings = false;

  // ── Navigation ──────────────────────────────────────────────────────
  void _selectCategoryState(HsCategory c) {
    mode = HsListMode.category;
    selectedCat = c;
    selectedCategory = c.en;
    subFilterQuery = '';
    update();
    _loadSubServices(c);
    _loadCategoryDetail(c.id);
  }

  void openCategory(HsCategory c) {
    _selectCategoryState(c);
    Get.toNamed(Routes.HOME_SERVICE_LIST);
  }

  /// Open a category by id (used from "popular" cards / search categories).
  void openCategoryById(String id, String enName) {
    openCategory(HsCategory(enName, enName, hsCatIcon(enName), id: id));
  }

  void openAll() => openSearch();

  void openSearch() {
    mode = HsListMode.search;
    query = '';
    searchItems = [];
    update();
    Get.toNamed(Routes.HOME_SERVICE_LIST);
  }

  Future<void> reviewBooking() async {
    if (totalItems == 0) return;
    // One last check before the address/schedule/payment screen — e.g. extra
    // charges the admin flagged on an item in this cart.
    final noted =
        cartItems.where((s) => s.importantNotes.isNotEmpty).toList();
    if (noted.isNotEmpty) {
      await showImportantNotesDialog(noted);
    }
    // Starting a fresh booking — drop any previous booking so summary/amount
    // getters reflect the current cart, not a completed one.
    lastBooking = null;
    Get.toNamed(Routes.HS_CONFIRM);
    // Refresh VAT/payment settings so the bill honours the current server-side
    // `services_vat_enabled` flag (no VAT when it's off), then load schedule +
    // payment options for the confirm screen.
    _refreshSettings();
    if (_dates.isEmpty) await _loadDates();
    if (methods.isEmpty) await _loadMethods();
  }

  /// Re-pull `/api/v1/settings` so a server-side VAT toggle takes effect
  /// without an app restart, then rebuild the bill.
  Future<void> _refreshSettings() async {
    if (!Get.isRegistered<SettingsService>()) return;
    await SettingsService.to.load();
    update();
  }

  /// Cart icon tap → open the cart (confirm) page, or notify when empty.
  void openCart() {
    if (totalItems == 0) {
      SnackHelper.error('কার্টে কোনো সার্ভিস নেই');
      return;
    }
    reviewBooking();
  }

  Future<void> _loadDates() async {
    loadingDates = true;
    update();
    try {
      _dates = await _repo.fetchScheduleDates();
      selectedBookingDate = 0;
      if (_dates.isNotEmpty) await _loadSlots(_dates.first.date);
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingDates = false;
      update();
    }
  }

  Future<void> loadSlotsForSelectedDate() async {
    final d = _selectedDate;
    if (d != null) await _loadSlots(d.date);
  }

  Future<void> _loadSlots(String date) async {
    loadingSlots = true;
    update();
    try {
      slots = await _repo.fetchTimeSlots(date);
      final firstFree = slots.firstWhereOrNull((s) => s.available);
      selectedSlotKey = firstFree?.key ?? '';
    } catch (_) {
    } finally {
      loadingSlots = false;
      update();
    }
  }

  Future<void> _loadMethods() async {
    loadingMethods = true;
    update();
    try {
      methods = await _repo.fetchPaymentMethods();
      final def = await _repo.fetchDefaultPaymentMethod();
      selectedMethodKey = def.isNotEmpty
          ? def
          : (methods.firstWhereOrNull((m) => m.enabled)?.key ?? '');
    } catch (_) {
    } finally {
      loadingMethods = false;
      update();
    }
  }

  // Error-snackbar title for this module.
  static String get _moduleTitle => 'Home Service'.tr;

  Future<void> placeBooking() async {
    if (placing) return;
    if (cartItems.isEmpty) {
      SnackHelper.error('No services selected'.tr, title: _moduleTitle);
      return;
    }
    final d = _selectedDate;
    if (d == null || selectedSlotKey.isEmpty) {
      SnackHelper.error('Select a date & time slot'.tr, title: _moduleTitle);
      return;
    }
    if (addressCtrl.text.trim().isEmpty) {
      SnackHelper.error('Enter a service address'.tr, title: _moduleTitle);
      return;
    }
    placing = true;
    update();
    try {
      address = addressCtrl.text.trim();
      final categoryId = cartItems.first.categoryId;
      final payload = <String, dynamic>{
        'category_id': categoryId,
        'address': address,
        if (addressLat != null) 'lat': addressLat,
        if (addressLng != null) 'lng': addressLng,
        'scheduled_at': '${d.date}T00:00:00+06:00',
        'time_slot': selectedSlotKey,
        'notes': notesCtrl.text.trim(),
        'payment_method':
            selectedMethodKey.isNotEmpty ? selectedMethodKey : 'cash',
        'items': cartItems
            .map((s) => {
                  'sub_service_id': s.id,
                  if (s.variantId != null) 'variant_id': s.variantId,
                  'quantity': qtyOf(s),
                })
            .toList(),
      };
      // Online payment (SSLCommerz sandbox): initiate → checkout → attach the
      // gateway's val_id + tran_id to the booking payload. Reuse an already
      // successful payment so a retry never charges the same booking twice.
      if (SslcommerzPay.isOnline(selectedMethodKey)) {
        var pay = _paidPayment;
        if (pay == null || !pay.success) {
          // Charge the current cart total incl. 5% VAT (matches what the
          // backend requires), never a stale amount from a previous booking.
          pay = await SslcommerzPay.checkout(
            amount: cartPayable.toDouble(),
            productName: bookingSummary,
            category: 'homeservice',
          );
          if (!pay.success) {
            SnackHelper.error('পেমেন্ট সম্পন্ন হয়নি', title: _moduleTitle);
            placing = false;
            update();
            return;
          }
          _paidPayment = pay;
        }
        payload['payment_method'] = 'sslcommerz';
        payload['val_id'] = pay.valId;
        payload['tran_id'] = pay.tranId;
      }
      // Capture the cart summary before clearing (the booking response may
      // not echo the items back) — every distinct line, not just the first.
      lastCartSummary = cartItems.isEmpty
          ? ''
          : cartItems.map((s) => '${s.displayName} ×${qtyOf(s)}').join(', ');
      lastBooking = await _repo.book(payload);
      _cart.clear();
      _paidPayment = null; // booking succeeded — payment consumed
      Get.toNamed(Routes.HS_PLACED);
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''),
          title: _moduleTitle);
    } finally {
      placing = false;
      update();
    }
  }

  Future<void> trackBooking() async {
    // Always open the tracking page using the booking we already have, then
    // refresh from the API when we have a real id. (The create response may
    // omit a top-level id, which previously made this button do nothing.)
    trackedBooking = lastBooking ?? trackedBooking;
    update();
    Get.toNamed(Routes.HS_TRACKING);
    final id = (lastBooking?.id.isNotEmpty ?? false)
        ? lastBooking!.id
        : (trackedBooking?.id ?? '');
    if (id.isNotEmpty) {
      _startLiveTracking(id);
      await _loadTrack(id);
    }
  }

  Future<void> openBooking(ServiceBooking b) async {
    trackedBooking = b;
    lastBooking = b;
    update();
    Get.toNamed(Routes.HS_TRACKING);
    _startLiveTracking(b.id);
    await _loadTrack(b.id);
  }

  /// Manual refresh from the tracking screen — re-pulls the booking (and the
  /// provider's latest location) and recomputes the distance. The live
  /// WebSocket subscription (started in trackBooking/openBooking) keeps the
  /// map current in between — this is just a belt-and-braces manual option.
  Future<void> refreshTracking() async {
    final id = trackedBooking?.id ?? lastBooking?.id ?? '';
    if (id.isNotEmpty) await _loadTrack(id);
  }

  // ── Live provider location (WebSocket) ───────────────────────────────
  //
  // Backend pushes on booking:<id>:location (GPS pings) and
  // booking:<id>:status (status transitions) — see
  // internal/services/service_realtime_service.go. Subscribed for as long
  // as the tracking screen is open; HsTrackingView already renders
  // trackedBooking.providerLat/Lng reactively, so patching those fields +
  // calling update() is all a location push needs to do.
  StreamSubscription<Map<String, dynamic>>? _liveTrackSub;
  String? _liveTrackBookingId;

  void _startLiveTracking(String bookingId) {
    _stopLiveTracking();
    _liveTrackBookingId = bookingId;
    final locationTopic = 'booking:$bookingId:location';
    final statusTopic = 'booking:$bookingId:status';
    final socket = HomeServiceSocketService.instance;
    socket.subscribe(locationTopic);
    socket.subscribe(statusTopic);
    _liveTrackSub = socket.events.listen((env) {
      final topic = env['topic']?.toString() ?? '';
      if (trackedBooking?.id != bookingId) return;
      final data = env['data'];
      if (data is! Map) return;
      if (topic == locationTopic) {
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat == null || lng == null) return;
        trackedBooking!.providerLat = lat;
        trackedBooking!.providerLng = lng;
        _updateProviderDistance();
        update();
      } else if (topic == statusTopic) {
        // Status transitions carry their own history/labels — simplest to
        // just re-pull rather than duplicate that logic here.
        _loadTrack(bookingId);
      }
    });
  }

  void _stopLiveTracking() {
    if (_liveTrackBookingId != null) {
      final socket = HomeServiceSocketService.instance;
      socket.unsubscribe('booking:$_liveTrackBookingId:location');
      socket.unsubscribe('booking:$_liveTrackBookingId:status');
    }
    _liveTrackSub?.cancel();
    _liveTrackSub = null;
    _liveTrackBookingId = null;
  }

  /// Called via the tracking screen's PopScope on any exit path (back
  /// button, gesture, or system back) so the live subscription doesn't
  /// linger once the user has left it.
  void stopLiveTrackingOnLeave() => _stopLiveTracking();

  Future<void> _loadTrack(String id) async {
    loadingTrack = true;
    update();
    try {
      trackedBooking = await _repo.fetchBooking(id);
      lastBooking = trackedBooking;
      timeline = await _repo.fetchTimeline(id);
      paymentSummary = await _repo.fetchPaymentSummary(id);
      // Only a completed booking can carry a review — skip the extra
      // round-trip otherwise.
      if (trackedBooking?.status.toLowerCase() == 'completed') {
        await loadMyReview();
      }
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingTrack = false;
      update();
    }
    // Compute the distance from the user to the provider (best-effort, after
    // the main load so a slow GPS fix doesn't block the screen).
    _updateProviderDistance();
  }

  // ── Paying an outstanding balance online ────────────────────────────
  //
  // Independent of how the booking was originally paid — cash, bkash,
  // whatever — the customer can always top up what's still owed via the
  // gateway. This never touches the provider's side: only a customer's own
  // action here can produce an online-method ServicePayment row, and the
  // provider app's cash-collection flow is a completely separate action.

  /// Ledger for the currently tracked booking (amount / paid_so_far /
  /// outstanding). Null until the first successful _loadTrack.
  ServicePaymentSummary? paymentSummary;
  bool isPayingOnline = false;

  Future<void> payOutstandingOnline() async {
    final booking = trackedBooking ?? lastBooking;
    final summary = paymentSummary;
    if (booking == null || summary == null || !summary.hasOutstanding) return;
    if (isPayingOnline) return;
    isPayingOnline = true;
    update();

    try {
      final pay = await SslcommerzPay.checkout(
        amount: summary.outstanding,
        productName:
            bookingSummary.isNotEmpty ? bookingSummary : 'Home service balance',
        category: 'homeservice',
      );
      if (!pay.success) {
        SnackHelper.error('পেমেন্ট সম্পন্ন হয়নি', title: _moduleTitle);
        return;
      }
      paymentSummary = await _repo.payBookingOnline(
        booking.id,
        method: 'sslcommerz',
        amount: summary.outstanding,
        valId: pay.valId,
        tranId: pay.tranId,
      );
      // The booking's own payment_status may have flipped (e.g. to paid) —
      // refresh it so the invoice card and status note stay in sync with
      // the ledger we just updated.
      trackedBooking = await _repo.fetchBooking(booking.id);
      lastBooking = trackedBooking;
      SnackHelper.success('পেমেন্ট সম্পন্ন হয়েছে', title: _moduleTitle);
      // Paid online + completed → queue the dashboard review prompt.
      await _queueReviewPromptFor(booking.id);
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      isPayingOnline = false;
      update();
    }
  }

  // ── Promo code on an existing booking ───────────────────────────────
  //
  // Separate from a provider's own discount (applied only at final cash
  // collection, from the provider app) — this is the citizen's own
  // checkout-time-style discount, just redeemed after the booking already
  // exists instead of during it. Reduces Subtotal/Amount server-side, which
  // is why it's offered before the outstanding balance: the balance the
  // customer is about to pay should already reflect it.

  bool isApplyingPromo = false;

  Future<void> applyPromoCode(String code) async {
    final booking = trackedBooking ?? lastBooking;
    if (booking == null || isApplyingPromo) return;
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      SnackHelper.error('প্রোমো কোড লিখুন', title: _moduleTitle);
      return;
    }
    isApplyingPromo = true;
    update();

    try {
      trackedBooking = await _repo.applyPromoCode(booking.id, trimmed);
      lastBooking = trackedBooking;
      // The discount changed Amount/Subtotal server-side — refresh the
      // ledger too so the outstanding figure (and the "Pay online" button)
      // reflect the new, lower balance immediately.
      paymentSummary = await _repo.fetchPaymentSummary(booking.id);
      SnackHelper.success('প্রোমো কোড প্রয়োগ হয়েছে', title: _moduleTitle);
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''),
          title: _moduleTitle);
    } finally {
      isApplyingPromo = false;
      update();
    }
  }

  /// Get the user's location and compute the straight-line distance to the
  /// assigned provider's shared location. No-op when either is unavailable.
  Future<void> _updateProviderDistance() async {
    final b = trackedBooking;
    if (b == null || !b.hasProviderLocation) {
      providerDistanceKm = null;
      update();
      return;
    }
    final pos = await LocationService.getCurrentPosition();
    final lat = pos?.latitude ?? LocationService.cachedLat;
    final lng = pos?.longitude ?? LocationService.cachedLng;
    if (lat == null || lng == null) {
      providerDistanceKm = null;
      update();
      return;
    }
    userLat = lat;
    userLng = lng;
    final meters =
        Geolocator.distanceBetween(lat, lng, b.providerLat!, b.providerLng!);
    providerDistanceKm = meters / 1000.0;
    update();
  }

  Future<void> fetchMyBookings() async {
    loadingMyBookings = true;
    update();
    try {
      myBookings = await _repo.fetchMyBookings();
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingMyBookings = false;
      update();
    }
  }

  void openMyBookings() {
    fetchMyBookings();
    Get.toNamed(Routes.HS_MY_BOOKINGS);
  }

  // ── Rating / dispute ────────────────────────────────────────────────

  /// True once the customer has submitted their review — locks the review
  /// form (see RateServiceView) against a second submission.
  bool hasReviewed = false;
  int? myReviewStars;
  String myReviewComment = '';

  /// pending | approved | rejected, as set by the admin moderation queue.
  String myReviewStatus = '';

  /// The provider's phone + chat stay available until an admin APPROVES
  /// the review — not merely until it's submitted. A review sitting in the
  /// moderation queue may still need the customer and provider to talk
  /// (and the admin may reject it), so contact is only withdrawn once the
  /// review is final. Drives the contact card on the tracking screen and
  /// the chat/call actions on the details screen.
  bool get reviewApproved => myReviewStatus == 'approved';

  Future<void> loadMyReview() async {
    final id = trackedBooking?.id ?? lastBooking?.id;
    if (id == null) return;
    try {
      final r = await _repo.fetchMyReview(id);
      hasReviewed = r != null;
      myReviewStars = r?['stars'] as int?;
      myReviewComment = (r?['comment'] as String?) ?? '';
      myReviewStatus = (r?['moderation_status'] as String?) ?? '';
      update();
    } catch (_) {
      // Silent — the form just won't pre-lock; a genuine second submit
      // still gets rejected server-side.
    }
  }

  Future<bool> submitRating(int stars, String comment,
      {List<String> tags = const []}) async {
    final id = trackedBooking?.id ?? lastBooking?.id;
    if (id == null) return false;
    // Defence in depth — the Rate screen shouldn't be reachable unpaid, but
    // never let an unpaid review through (the server rejects it too).
    if (!canReview && !hasReviewed) {
      SnackHelper.error(
          'Please complete the payment before rating your provider'.tr);
      return false;
    }
    try {
      final res = await _repo.rate(id, stars, comment, tags: tags);
      if (res.success) {
        SnackHelper.success(res.message.isNotEmpty ? res.message : 'Thank you');
        hasReviewed = true;
        myReviewStars = stars;
        myReviewComment = comment;
        // A fresh review always lands in the moderation queue — contact
        // options stay open until an admin approves it.
        myReviewStatus = 'pending';
        // Reviewed → clear any dashboard prompt for this booking.
        await _clearReviewPrompt(id);
        update();
        return true;
      }
      SnackHelper.error(res.message);
      return false;
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
      return false;
    }
  }

  /// Answers the post-review "will you book this service again?" popup.
  /// Fire-and-forget from the UI's point of view — either answer just
  /// closes the dialog, so failures are swallowed rather than shown as an
  /// error (this is a courtesy prompt, not a required step).
  Future<void> submitReorderInterest(bool wantsReorder) async {
    final id = trackedBooking?.id ?? lastBooking?.id;
    if (id == null) return;
    try {
      await _repo.submitReorderInterest(id, wantsReorder);
    } catch (_) {}
  }

  Future<bool> submitDispute(String reason, String description) async {
    final id = trackedBooking?.id ?? lastBooking?.id;
    if (id == null) return false;
    try {
      final res = await _repo.dispute(id, reason, description);
      if (res.success) {
        SnackHelper.success(
            res.message.isNotEmpty ? res.message : 'Dispute opened');
        return true;
      }
      SnackHelper.error(res.message);
      return false;
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
      return false;
    }
  }

  // ── Editing a placed order ──────────────────────────────────────────
  // The booking is the source of truth: every mutation returns the whole
  // booking with server-recomputed totals, and we swap our copy for it
  // rather than adjusting quantities locally. That way the invoice on
  // screen is always the invoice the server will bill.

  /// Set while a line is being changed, so the row can show a spinner and
  /// reject a second tap. Holds the item id, or `_busyAll` for whole-order
  /// operations.
  String? mutatingItemId;
  static const String _busyAll = '*';

  bool get orderBusy => mutatingItemId != null;
  bool isMutating(String itemId) => mutatingItemId == itemId;

  /// The booking currently open in the details screen.
  ServiceBooking? get orderBooking => trackedBooking ?? lastBooking;

  bool get canEditOrder {
    final b = orderBooking;
    return b != null && !b.locked;
  }

  /// Parts catalogue for the open booking's category, loaded lazily the
  /// first time the user opens the "add part" sheet.
  List<ServiceItem> categoryItems = [];
  bool loadingCategoryItems = false;

  /// Sub-services offered in the "add a service" sheet. Deliberately
  /// separate from [subServices], which backs the browse-and-book list —
  /// loading into that would wipe the list the user came from.
  List<HsServiceItem> addableServices = [];
  bool loadingAddableServices = false;

  Future<void> loadAddableServices() async {
    final b = orderBooking;
    if (b == null || b.categoryId.isEmpty) return;
    loadingAddableServices = true;
    addableServices = [];
    update();
    try {
      final list = await _repo.fetchSubServices(b.categoryId);
      // Jobs already on the order are filtered out — changing an existing
      // line's quantity is what the stepper on the row is for, and showing
      // it twice invites the user to add a duplicate line instead.
      final present = b.items.map((i) => i.subServiceId).toSet();
      addableServices = list
          .where((s) => !present.contains(s.id))
          .map((s) => HsServiceItem.fromApi(s, categoryName: b.categoryName))
          .toList();
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      loadingAddableServices = false;
      update();
    }
  }

  /// Runs an edit and adopts the returned booking. Errors surface as a
  /// snack and leave the previous booking untouched — a failed edit must
  /// never leave a half-applied invoice on screen.
  Future<bool> _mutateOrder(
    String busyKey,
    Future<ServiceBooking> Function() action,
  ) async {
    if (orderBusy) return false;
    mutatingItemId = busyKey;
    update();
    try {
      final updated = await action();
      trackedBooking = updated;
      lastBooking = updated;
      return true;
    } catch (e) {
      SnackHelper.error(e.toString().replaceFirst('Exception: ', ''));
      return false;
    } finally {
      mutatingItemId = null;
      update();
    }
  }

  Future<void> changeTaskQuantity(ServiceBookingItem item, int delta) async {
    final b = orderBooking;
    if (b == null) return;
    final next = item.quantity + delta;
    // Dropping to zero means "remove", which has its own endpoint and its
    // own last-job guard on the server.
    if (next < 1) {
      await removeTask(item);
      return;
    }
    await _mutateOrder(
      item.id,
      () => _repo.updateBookingTask(b.id, item.id, quantity: next),
    );
  }

  Future<void> removeTask(ServiceBookingItem item) async {
    final b = orderBooking;
    if (b == null) return;
    final ok = await _mutateOrder(
      item.id,
      () => _repo.removeBookingTask(b.id, item.id),
    );
    if (ok) SnackHelper.success('${item.name} removed'.tr);
  }

  /// Adds sub-services chosen in the "add job" sheet. Quantities come from
  /// the same cart map the booking flow uses, so the picker can reuse the
  /// existing stepper widgets. A key is either a plain sub-service id, or
  /// "subServiceId::variantId" for a priced variant (e.g. AC capacity) —
  /// same convention the main booking cart keys a variant line with (see
  /// _cartKey) — so one service can appear more than once here, each at a
  /// different variant's price.
  Future<bool> addTasks(Map<String, int> selection) async {
    final b = orderBooking;
    if (b == null || selection.isEmpty) return false;
    final items = selection.entries.where((e) => e.value > 0).map((e) {
      final parts = e.key.split('::');
      return {
        'sub_service_id': parts.first,
        if (parts.length > 1) 'variant_id': parts[1],
        'quantity': e.value,
      };
    }).toList();
    if (items.isEmpty) return false;
    final ok = await _mutateOrder(
      _busyAll,
      () => _repo.addBookingTasks(b.id, items),
    );
    if (ok) SnackHelper.success('Services added to your order'.tr);
    return ok;
  }

  Future<void> loadCategoryItems() async {
    final b = orderBooking;
    if (b == null || b.categoryId.isEmpty) return;
    loadingCategoryItems = true;
    update();
    try {
      categoryItems = await _repo.fetchCategoryItems(b.categoryId);
    } catch (e) {
      // A missing parts catalogue is not an error worth blocking on — the
      // sheet simply shows its empty state.
      categoryItems = [];
    } finally {
      loadingCategoryItems = false;
      update();
    }
  }

  Future<bool> addPart(ServiceItem item, double quantity) async {
    final b = orderBooking;
    if (b == null) return false;
    final ok = await _mutateOrder(
      _busyAll,
      () => _repo.addExtraItem(b.id, item.id, quantity),
    );
    if (ok) SnackHelper.success('${item.name} added'.tr);
    return ok;
  }

  Future<void> removePart(ServiceBookingExtraItem part) async {
    final b = orderBooking;
    if (b == null) return;
    final ok = await _mutateOrder(
      part.id,
      () => _repo.removeExtraItem(b.id, part.id),
    );
    if (ok) SnackHelper.success('${part.name} removed'.tr);
  }

  /// Re-pulls the open booking after an external change (provider added a
  /// part, status moved on). Also refreshes the payment ledger — the
  /// details screen renders the outstanding balance from paymentSummary,
  /// which would otherwise stay stale after the provider collects cash.
  ///
  /// [showSpinner] drives the details screen's manual refresh button; the
  /// silent (default) form is used by the post-mutation reloads.
  bool refreshingOrder = false;

  Future<void> refreshOrder({bool showSpinner = false}) async {
    final id = orderBooking?.id ?? '';
    if (id.isEmpty || refreshingOrder) return;
    if (showSpinner) {
      refreshingOrder = true;
      update();
    }
    try {
      final b = await _repo.fetchBooking(id);
      trackedBooking = b;
      lastBooking = b;
      paymentSummary = await _repo.fetchPaymentSummary(id);
    } catch (_) {
      // Silent — the screen keeps showing the last good copy.
    } finally {
      refreshingOrder = false;
      update();
    }
  }

  // ── Navigation (misc) ───────────────────────────────────────────────
  void viewBookingDetails() => Get.toNamed(Routes.HS_DETAILS);
  void openEditOrder() => Get.toNamed(Routes.HS_EDIT_ORDER);
  void rateService() {
    // Reviewing is only for a completed + fully-paid booking. Already-reviewed
    // bookings still open the screen so the customer can read theirs back.
    if (!canReview && !hasReviewed) {
      SnackHelper.error(
          'Please complete the payment before rating your provider'.tr);
      return;
    }
    Get.toNamed(Routes.HS_RATE);
  }

  void openChat() {
    if (!chatAvailable) {
      SnackHelper.error(chatUnavailableReason, title: _moduleTitle);
      return;
    }
    final id = _activeBooking?.id;
    if (id == null || id.isEmpty) return;
    Get.toNamed(Routes.HS_CHAT, arguments: id);
  }

  void openSubscriptions() => Get.toNamed(Routes.HS_SUBSCRIPTIONS);

  /// Dial the assigned provider directly from the tracking screen — same
  /// tel: launch pattern the ambulance module uses for its hotline.
  Future<void> callProvider() async {
    final phone = trackedBooking?.provider?.phone ?? '';
    if (phone.isEmpty) {
      SnackHelper.error('ফোন নম্বর পাওয়া যায়নি', title: _moduleTitle);
      return;
    }
    try {
      await launchUrl(Uri.parse('tel:$phone'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      SnackHelper.error('ডায়াল করা যায়নি', title: _moduleTitle);
    }
  }

  /// Opens the device's SMS app addressed to the provider — a plain SMS,
  /// distinct from the in-app chat (openChat), for when the citizen wants
  /// to reach the provider outside the app.
  Future<void> messageProvider() async {
    final phone = trackedBooking?.provider?.phone ?? '';
    if (phone.isEmpty) {
      SnackHelper.error('ফোন নম্বর পাওয়া যায়নি', title: _moduleTitle);
      return;
    }
    try {
      await launchUrl(Uri.parse('sms:$phone'),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      SnackHelper.error('মেসেজ পাঠানো যায়নি', title: _moduleTitle);
    }
  }

  /// Returns to the Home Service landing page. Category tiles on the app's
  /// main home screen push straight to HOME_SERVICE_LIST without ever
  /// putting HOME_SERVICE on the stack, so searching only for HOME_SERVICE
  /// would never match and Get.until would spin forever trying to pop past
  /// the root Dashboard route (blank/frozen screen). Stopping at isFirst
  /// guarantees termination; push HOME_SERVICE on top if we landed short of it.
  void backToHomeService() {
    Get.until(
        (route) => route.settings.name == Routes.HOME_SERVICE || route.isFirst);
    if (Get.currentRoute != Routes.HOME_SERVICE) {
      Get.toNamed(Routes.HOME_SERVICE);
    }
  }

  @override
  void onClose() {
    _stopLiveTracking();
    addressCtrl.dispose();
    notesCtrl.dispose();
    super.onClose();
  }
}
