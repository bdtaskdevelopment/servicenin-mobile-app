import 'dart:convert';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

dynamic _dec(dynamic src) => src is String ? jsonDecode(src) : src;
String _str(dynamic v) => v?.toString().trim() ?? '';

/// Picks the Bangla text when the app language is Bangla (falling back to the
/// English value), otherwise the English text.
String _localized(String en, String bn) {
  final isBn = Get.locale?.languageCode == 'bn';
  if (isBn && bn.isNotEmpty) return bn;
  return en.isNotEmpty ? en : bn;
}

int _int(dynamic v) =>
    v is int ? v : int.tryParse(_str(v)) ?? (v is num ? v.toInt() : 0);
double? _dbl(dynamic v) => v == null
    ? null
    : (v is num ? v.toDouble() : double.tryParse(v.toString()));

/// Admin-set discount, or null when none. Mirrors models.HasDiscount on the
/// backend: only a positive value strictly below the price is a markdown.
int? _discountOrNull(dynamic v, int price) {
  if (v == null) return null;
  final d = _int(v);
  return d > 0 && d < price ? d : null;
}

/// Price the customer actually pays: the discount when one applies, else price.
int effectivePrice(int price, int? discount) => discount ?? price;

dynamic _data(dynamic src) {
  final d = _dec(src);
  return d is Map && d.containsKey('data') ? d['data'] : d;
}

// ── Category ────────────────────────────────────────────────────────
class ServiceCategory {
  ServiceCategory({
    required this.id,
    required this.name,
    required this.nameBn,
    required this.iconUrl,
    required this.description,
    required this.basePrice,
    required this.bookingCount,
    this.discountPrice,
  });

  final String id;
  final String name;
  final String nameBn;
  final String iconUrl;
  final String description;
  final int basePrice;
  final int bookingCount;

  /// Admin markdown, null when none applies. See [effectivePrice].
  final int? discountPrice;

  String get displayName => _localized(name, nameBn);
  bool get hasDiscount => discountPrice != null;
  int get effective => effectivePrice(basePrice, discountPrice);
  String get priceLabel => '৳$effective';
  String? get originalPriceLabel => hasDiscount ? '৳$basePrice' : null;

  factory ServiceCategory.fromMap(Map<String, dynamic> j) {
    final base = _int(j['base_price']);
    return ServiceCategory(
      id: _str(j['id']),
      name: _str(j['name']),
      nameBn: _str(j['name_bn']),
      iconUrl: _str(j['icon_url']),
      description: _str(j['description']),
      basePrice: base,
      discountPrice: _discountOrNull(j['discount_price'], base),
      bookingCount: _int(j['booking_count']),
    );
  }

  static List<ServiceCategory> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceCategory.fromMap(e.cast<String, dynamic>()))
        .toList();
  }

  /// Parses the popular envelope `{ data: { services: [...] } }`.
  static List<ServiceCategory> popularFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is Map && d['services'] is List
        ? d['services'] as List
        : (d is List ? d : const []);
    return list
        .whereType<Map>()
        .map((e) => ServiceCategory.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

/// One admin-authored Q&A pair shown in a category's FAQ section (e.g.
/// "Do you bring your own tools?" under "AC Repair & Service").
class ServiceCategoryFaq {
  ServiceCategoryFaq({required this.question, required this.answer});
  final String question;
  final String answer;

  factory ServiceCategoryFaq.fromMap(Map<String, dynamic> j) =>
      ServiceCategoryFaq(
        question: _str(j['question']),
        answer: _str(j['answer']),
      );
}

/// GET /services/categories/:id — a category's Description, Terms &
/// Conditions and FAQs, on-screen in that exact order on the category's
/// sub-service list page. The category's own name/icon/price and its
/// sub-service list are already held separately (HsCategory / subServices),
/// so this only carries the three extra sections.
class ServiceCategoryDetail {
  ServiceCategoryDetail({
    required this.description,
    required this.termsConditions,
    required this.faqs,
  });
  final String description;
  final String termsConditions;
  final List<ServiceCategoryFaq> faqs;

  static ServiceCategoryDetail fromResponse(dynamic src) {
    final d = (_data(src) as Map).cast<String, dynamic>();
    final faqsRaw = d['faqs'] is List ? d['faqs'] as List : const [];
    return ServiceCategoryDetail(
      description: _str(d['description']),
      termsConditions: _str(d['terms_conditions']),
      faqs: faqsRaw
          .whereType<Map>()
          .map((e) => ServiceCategoryFaq.fromMap(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}

// ── Sub-service ─────────────────────────────────────────────────────
class SubService {
  SubService({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.nameBn,
    required this.description,
    required this.price,
    required this.durationMin,
    this.discountPrice,
    this.variants = const [],
    this.iconUrl = '',
    this.importantNotes = '',
  });

  final String id;
  final String categoryId;
  final String name;
  final String nameBn;
  final String description;
  final int price;

  /// Admin markdown on [price], null when none applies.
  final int? discountPrice;
  final int durationMin;

  /// Admin-authored rich HTML (Quill) shown as a notice BEFORE the citizen
  /// adds this sub-service to the cart or picks a variant — e.g. extra
  /// charges that may apply. Empty when the admin hasn't set one.
  final String importantNotes;

  int get effective => effectivePrice(price, discountPrice);

  /// Admin-uploaded image — may be a full URL (S3) or a server-relative path
  /// (`/static/...`, local dev storage). Empty when no image is set, in
  /// which case the app falls back to a generic icon.
  final String iconUrl;

  /// Further priced choices under this sub-service — e.g. AC capacity
  /// (1/1.5/2/3/4 Ton). Empty for a plain sub-service, which the citizen app
  /// adds straight to the cart at [price]; when non-empty the app lets the
  /// customer pick one inline (see the accordion row in HsServiceListView)
  /// and uses that variant's own price instead.
  final List<SubServiceVariant> variants;

  String get displayName => _localized(name, nameBn);
  String get durationLabel => durationMin > 0 ? '$durationMin min' : '';

  factory SubService.fromMap(Map<String, dynamic> j) {
    final price = _int(j['price']);
    return SubService(
      id: _str(j['id']),
      categoryId: _str(j['category_id']),
      name: _str(j['name']),
      nameBn: _str(j['name_bn']),
      description: _str(j['description']),
      price: price,
      discountPrice: _discountOrNull(j['discount_price'], price),
      durationMin: _int(j['duration_min']),
      variants: SubServiceVariant.listFromJson(j['variants']),
      iconUrl: _str(j['icon_url']),
      importantNotes: _str(j['important_notes']),
    );
  }

  static List<SubService> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => SubService.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

/// A priced option under a [SubService] — e.g. "1.5 Ton" for "AC Jet Wash".
class SubServiceVariant {
  SubServiceVariant({
    required this.id,
    required this.subServiceId,
    required this.name,
    required this.nameBn,
    required this.price,
    this.discountPrice,
  });

  final String id;
  final String subServiceId;
  final String name;
  final String nameBn;
  final int price;

  /// Admin markdown on [price], null when none applies.
  final int? discountPrice;

  String get displayName => _localized(name, nameBn);
  int get effective => effectivePrice(price, discountPrice);

  factory SubServiceVariant.fromMap(Map<String, dynamic> j) {
    final price = _int(j['price']);
    return SubServiceVariant(
      id: _str(j['id']),
      subServiceId: _str(j['sub_service_id']),
      name: _str(j['name']),
      nameBn: _str(j['name_bn']),
      price: price,
      discountPrice: _discountOrNull(j['discount_price'], price),
    );
  }

  static List<SubServiceVariant> listFromJson(dynamic src) {
    final list = src is List ? src : const [];
    return list
        .whereType<Map>()
        .map((e) => SubServiceVariant.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Search result ───────────────────────────────────────────────────
class ServiceSearchResult {
  ServiceSearchResult({required this.categories, required this.subServices});
  final List<ServiceCategory> categories;
  final List<SubService> subServices;

  factory ServiceSearchResult.fromResponse(dynamic src) {
    final d = _data(src);
    final map = d is Map ? d : const {};
    final cats =
        map['categories'] is List ? map['categories'] as List : const [];
    final subs =
        map['sub_services'] is List ? map['sub_services'] as List : const [];
    return ServiceSearchResult(
      categories: cats
          .whereType<Map>()
          .map((e) => ServiceCategory.fromMap(e.cast<String, dynamic>()))
          .toList(),
      subServices: subs
          .whereType<Map>()
          .map((e) => SubService.fromMap(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}

// ── Schedule date ───────────────────────────────────────────────────
class ServiceScheduleDate {
  ServiceScheduleDate(
      {required this.date, required this.day, required this.label});
  final String date; // 2026-06-09
  final String day; // Tue
  final String label; // Today

  factory ServiceScheduleDate.fromMap(Map<String, dynamic> j) =>
      ServiceScheduleDate(
        date: _str(j['date']),
        day: _str(j['day']),
        label: _str(j['label']),
      );

  static List<ServiceScheduleDate> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is Map && d['dates'] is List ? d['dates'] as List : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceScheduleDate.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Time slot ───────────────────────────────────────────────────────
class ServiceTimeSlot {
  ServiceTimeSlot(
      {required this.key, required this.label, required this.available});
  final String key;
  final String label;
  final bool available;

  factory ServiceTimeSlot.fromMap(Map<String, dynamic> j) => ServiceTimeSlot(
        key: _str(j['key']),
        label: _str(j['label']),
        available: j['available'] == true,
      );

  static List<ServiceTimeSlot> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is Map && d['slots'] is List ? d['slots'] as List : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceTimeSlot.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Payment method ──────────────────────────────────────────────────
class ServicePaymentMethod {
  ServicePaymentMethod({
    required this.key,
    required this.label,
    required this.description,
    required this.enabled,
  });
  final String key;
  final String label;
  final String description;
  final bool enabled;

  factory ServicePaymentMethod.fromMap(Map<String, dynamic> j) =>
      ServicePaymentMethod(
        key: _str(j['key']),
        label: _str(j['label']),
        description: _str(j['description']),
        enabled: j['enabled'] == true,
      );

  static List<ServicePaymentMethod> listFromResponse(dynamic src) {
    final d = _data(src);
    final list =
        d is Map && d['methods'] is List ? d['methods'] as List : const [];
    return list
        .whereType<Map>()
        .map((e) => ServicePaymentMethod.fromMap(e.cast<String, dynamic>()))
        .toList();
  }

  static String defaultKey(dynamic src) {
    final d = _data(src);
    return d is Map ? _str(d['default']) : '';
  }
}

// ── Booking ─────────────────────────────────────────────────────────

/// One service job on a booking (a sub-service line, e.g. "AC servicing ×2").
///
/// `id` is what the edit endpoints address — `PATCH`/`DELETE
/// /bookings/{id}/items/{itemId}` take this, not `subServiceId`.
class ServiceBookingItem {
  ServiceBookingItem({
    required this.id,
    required this.subServiceId,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.name,
    required this.status,
    required this.notes,
    required this.addedByRole,
    required this.settled,
    required this.createdAt,
  });
  final String id;
  final String subServiceId;
  final int quantity;
  final int unitPrice;
  final int lineTotal;
  final String name;

  /// Per-job lifecycle, independent of the booking's own status: a
  /// provider can be mid-way through one job while another is still
  /// pending.
  final String status;
  final String notes;

  /// Empty for jobs placed with the original order; `customer`,
  /// `provider` or `admin` for anything added afterwards.
  final String addedByRole;
  final bool settled;
  final DateTime? createdAt;

  bool get addedLater => addedByRole.isNotEmpty;

  /// Mirrors the server's `taskEditable` guard. Once a provider starts a
  /// job it is frozen — changing the quantity underneath them would
  /// rewrite work already done. Kept in sync with serviceitem_repo.go.
  bool get editable {
    if (settled) return false;
    switch (status) {
      case '':
      case 'pending':
      case 'assigned':
      case 'declined':
        return true;
      default:
        return false;
    }
  }

  factory ServiceBookingItem.fromMap(Map<String, dynamic> j) {
    final sub = j['sub_service'] is Map ? j['sub_service'] as Map : const {};
    final variant = j['variant'] is Map ? j['variant'] as Map : const {};
    final subName = _str(sub['name']);
    final variantName = _str(variant['name']);
    return ServiceBookingItem(
      id: _str(j['id']),
      subServiceId: _str(j['sub_service_id']),
      quantity: _int(j['quantity']),
      unitPrice: _int(j['unit_price']),
      lineTotal: _int(j['line_total']),
      name: variantName.isEmpty ? subName : '$subName ($variantName)',
      status: _str(j['status']),
      notes: _str(j['notes']),
      addedByRole: _str(j['added_by_role']),
      settled: _str(j['settled_at']).isNotEmpty,
      createdAt: DateTime.tryParse(_str(j['created_at'])),
    );
  }
}

/// A stock-tracked part or consumable attached to a booking (engine oil,
/// screws, water). Distinct from [ServiceBookingItem]: those are labour,
/// these are materials drawn from the `ServiceItem` inventory catalogue.
///
/// Quantity is fractional because parts are sold by litre/metre/kg.
class ServiceBookingExtraItem {
  ServiceBookingExtraItem({
    required this.id,
    required this.itemId,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.name,
    required this.unit,
    required this.addedByRole,
    required this.createdAt,
    this.vatRate = 0,
    this.vatAmount = 0,
  });
  final String id;
  final String itemId;
  final double quantity;
  final int unitPrice;
  final int lineTotal;
  final String name;
  final String unit;
  final String addedByRole;
  final DateTime? createdAt;

  /// % snapshotted when the part was added, and this line's own VAT amount
  /// (lineTotal * vatRate / 100) — separate from the booking-wide Service
  /// VAT. Zero when this item carries no VAT.
  final int vatRate;
  final int vatAmount;

  /// Drops the trailing `.0` on whole quantities so "2 litre" doesn't
  /// render as "2.0 litre".
  String get quantityLabel => quantity == quantity.roundToDouble()
      ? '${quantity.round()}'
      : '$quantity';

  String get quantityWithUnit =>
      unit.isEmpty ? quantityLabel : '$quantityLabel $unit';

  factory ServiceBookingExtraItem.fromMap(Map<String, dynamic> j) {
    final it = j['item'] is Map ? j['item'] as Map : const {};
    return ServiceBookingExtraItem(
      id: _str(j['id']),
      itemId: _str(j['item_id']),
      quantity: _dbl(j['quantity']) ?? 0,
      unitPrice: _int(j['unit_price']),
      lineTotal: _int(j['line_total']),
      name: _str(it['name']),
      unit: _str(it['unit']),
      addedByRole: _str(j['added_by_role']),
      createdAt: DateTime.tryParse(_str(j['created_at'])),
      vatRate: _int(j['vat_rate']),
      vatAmount: _int(j['vat_amount']),
    );
  }
}

/// Imposes a stable display order on booking lines.
///
/// The server preloads items without an ORDER BY, and every line created
/// in the original booking shares one `created_at` (they are inserted in a
/// single transaction). Postgres therefore returns them in heap order,
/// which shifts when a row is UPDATEd — so changing one line's quantity
/// can reorder the list. On a screen with per-row +/− buttons that is
/// dangerous: the row under the user's finger moves between taps and the
/// next tap edits a different service.
///
/// Sorting by (createdAt, id) is a total order that never changes, since
/// id breaks the created_at tie deterministically.
List<T> _stableOrder<T>(
  List<T> items,
  DateTime? Function(T) createdAt,
  String Function(T) id,
) {
  final sorted = [...items];
  sorted.sort((a, b) {
    final ca = createdAt(a), cb = createdAt(b);
    if (ca != null && cb != null) {
      final c = ca.compareTo(cb);
      if (c != 0) return c;
    } else if (ca != null) {
      return -1;
    } else if (cb != null) {
      return 1;
    }
    return id(a).compareTo(id(b));
  });
  return sorted;
}

/// A row in the parts catalogue, offered when adding materials to a
/// booking. `stockQty` is live inventory — the server rejects an add that
/// exceeds it, so the picker greys these out rather than letting the
/// request fail.
class ServiceItem {
  ServiceItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.unitPrice,
    required this.stockQty,
    this.vatRate = 0,
  });
  final String id;
  final String name;
  final String unit;
  final int unitPrice;
  final double stockQty;

  /// Optional VAT % on this part, 0 = none. Not folded into [unitPrice] —
  /// the server adds it as its own line when the part is added to a booking.
  final int vatRate;

  bool get inStock => stockQty > 0;

  factory ServiceItem.fromMap(Map<String, dynamic> j) => ServiceItem(
        id: _str(j['id']),
        name: _str(j['name']),
        unit: _str(j['unit']),
        unitPrice: _int(j['unit_price']),
        stockQty: _dbl(j['stock_qty']) ?? 0,
        vatRate: _int(j['vat_rate']),
      );

  static List<ServiceItem> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceItem.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

/// The provider assigned to a booking (present once `status == assigned`).
class ServiceBookingProvider {
  ServiceBookingProvider({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.photoUrl,
    required this.rating,
    required this.totalJobs,
    required this.skills,
    this.employmentType = '',
  });

  final String id;
  final String fullName;
  final String phone;
  final String photoUrl;
  final double rating;
  final int totalJobs;
  final String skills;

  /// Mirrors models.HomeServiceProvider.EmploymentType on the backend —
  /// "third_party" or "in_house". A third-party provider isn't the
  /// company's own staff, so they don't collect cash on its behalf — see
  /// [isThirdParty], used to hide the Cash option on the payment-choice
  /// sheet for exactly these bookings.
  final String employmentType;
  bool get isThirdParty => employmentType == 'third_party';

  String get displayName => fullName.isNotEmpty ? fullName : 'Service provider';
  String get ratingLabel => rating > 0 ? rating.toStringAsFixed(1) : '—';

  String get initials {
    final parts =
        displayName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  factory ServiceBookingProvider.fromMap(Map<String, dynamic> j) =>
      ServiceBookingProvider(
        id: _str(j['id']),
        fullName: _str(j['full_name']),
        phone: _str(j['phone']),
        photoUrl: _str(j['photo_url']),
        rating: _dbl(j['rating']) ?? 0,
        totalJobs: _int(j['total_jobs']),
        skills: _str(j['skills']),
        employmentType: _str(j['employment_type']),
      );
}

class ServiceBooking {
  ServiceBooking({
    required this.id,
    required this.categoryId,
    required this.subServiceId,
    required this.address,
    required this.timeSlot,
    required this.status,
    required this.amount,
    required this.subtotal,
    required this.vatRate,
    required this.vatAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.invoiceNo,
    required this.joinCode,
    required this.categoryName,
    required this.subServiceName,
    required this.items,
    required this.extraItems,
    required this.baseAmount,
    required this.promoDiscount,
    this.promoCode = '',
    this.adminDiscountAmount = 0,
    this.adminDiscountByName = '',
    this.itemVatAmount = 0,
    this.roundOffAmount = 0,
    this.showVatBreakdown = true,
    required this.settled,
    required this.servicesSummary,
    required this.categoryNames,
    required this.isMultiCategory,
    this.notes = '',
    this.provider,
    this.providerLat,
    this.providerLng,
    this.locationUpdatedAt,
    this.scheduledAt,
    this.createdAt,
  });

  final String id;
  final String categoryId;
  final String subServiceId;
  final String address;
  final String timeSlot;
  final String status;
  final int amount;
  final int subtotal;
  final int vatRate;
  final int vatAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String invoiceNo;
  final String joinCode;
  final String categoryName;
  final String subServiceName;
  final List<ServiceBookingItem> items;
  final List<ServiceBookingExtraItem> extraItems;

  /// Flat call-out fee charged before any line items, frozen at booking
  /// time. Already included IN [subtotal] — never add this on top of it
  /// (see the invoice's own "Subtotal" line, which is the single source of
  /// truth). Kept only for recompute bookkeeping, not its own invoice row.
  final int baseAmount;
  final int promoDiscount;

  /// The redeemed coupon code, shown next to [promoDiscount] on the
  /// invoice ("Promo discount (CODE)") when non-empty.
  final String promoCode;

  /// A discount an admin applied directly to the invoice — distinct from
  /// [promoDiscount] (a customer-facing coupon). Shown as its own "Discount
  /// (by X)" line, separate from the promo discount line.
  final int adminDiscountAmount;
  final String adminDiscountByName;

  /// Sum of every extra item's own VAT — distinct from [vatAmount] (the
  /// booking-wide "Service VAT"). Folded into [amount] only when
  /// [showVatBreakdown] is true — see that field's doc comment.
  final int itemVatAmount;

  /// Admin-only manual adjustment on the final total, already folded into
  /// [amount]. The app never sets this — shown only when non-zero, and can
  /// be negative.
  final int roundOffAmount;

  /// Mirrors the backend's live "home_service_vat_show_breakdown" admin
  /// setting (same one the web/PDF invoice reads) — NOT a property of this
  /// particular booking, just passed along by the API at fetch time so every
  /// screen agrees with the invoice. When true, [vatAmount]/[itemVatAmount]
  /// are both already added into [amount] and should be shown as their own
  /// "Service VAT"/"Item VAT" lines. When false, the business absorbs VAT
  /// out of its own margin instead of charging the customer: [amount]
  /// does NOT include [vatAmount]/[itemVatAmount] (they're still populated
  /// as informational figures), so a client must NOT show them as separate
  /// addends — show an "Including VAT" note instead, same as the PDF
  /// invoice, or the numbers won't add up on screen. Defaults to true for
  /// any response that predates this field.
  final bool showVatBreakdown;
  final bool settled;
  final String servicesSummary;
  final List<String> categoryNames;
  final bool isMultiCategory;
  final String notes;
  final ServiceBookingProvider? provider;
  // Mutable — patched in place from live WebSocket location pushes
  // (HomeServiceSocketService) without re-fetching the whole booking.
  double? providerLat;
  double? providerLng;
  DateTime? locationUpdatedAt;
  final DateTime? scheduledAt;
  final DateTime? createdAt;

  /// True when the provider has shared a GPS location for live tracking.
  bool get hasProviderLocation => providerLat != null && providerLng != null;

  String get amountLabel => '৳$amount';
  String get subtotalLabel => '৳$subtotal';
  String get vatLabel => '৳$vatAmount';
  bool get hasItemVat => itemVatAmount != 0;
  bool get hasRoundOff => roundOffAmount != 0;

  /// True when VAT was actually charged but [showVatBreakdown] says not to
  /// show it as its own line — the "Including VAT" disclosure note should
  /// render instead. False (no note at all) for a zero-VAT booking, same as
  /// the PDF invoice.
  bool get hasHiddenVat =>
      !showVatBreakdown && (vatAmount != 0 || itemVatAmount != 0);

  String get title => subServiceName.isNotEmpty
      ? subServiceName
      : (categoryName.isNotEmpty ? categoryName : 'Service');

  /// All services on the booking — uses the server `services_summary`
  /// (e.g. "Gas Refill (R-32), Wall cleaning") so multi-category bookings show
  /// every service, falling back to the single title.
  String get servicesLabel =>
      servicesSummary.isNotEmpty ? servicesSummary : title;

  /// Comma-joined category names (e.g. "AC Repair · Home Cleaning").
  String get categoriesLabel => categoryNames.join(' · ');

  String get whenLabel {
    final dt = scheduledAt?.toLocal();
    final date = dt == null ? '' : DateFormat('d MMM, yyyy').format(dt);
    return [date, _slotLabel(timeSlot)].where((s) => s.isNotEmpty).join(' · ');
  }

  static String _slotLabel(String key) {
    switch (key) {
      case 'morning':
        return 'Morning';
      case 'midday':
        return 'Mid-day';
      case 'afternoon':
        return 'Afternoon';
      case 'evening':
        return 'Evening';
      case 'night':
        return 'Night';
      default:
        return key;
    }
  }

  bool get ongoing {
    final s = status.toLowerCase();
    return s != 'completed' && s != 'cancelled' && s != 'canceled';
  }

  /// Mirrors the server's `ServiceBooking.IsLocked()`. The server enforces
  /// this regardless; the app checks it only to decide whether to offer
  /// the edit affordance at all, rather than letting the user compose a
  /// change that is guaranteed to be rejected.
  ///
  /// Note payment is deliberately *not* a lock: a fully-paid booking can
  /// still grow, and the balance simply re-derives.
  bool get locked {
    if (settled) return true;
    switch (status.toLowerCase()) {
      case 'completed':
      case 'closed':
      case 'cancelled':
      case 'canceled':
      case 'declined':
        return true;
      default:
        return false;
    }
  }

  /// Why the order can't be changed, for display next to a disabled
  /// button. Empty when it is editable.
  String get lockReason {
    if (!locked) return '';
    if (settled)
      return 'This order has been settled and can no longer be changed.';
    switch (status.toLowerCase()) {
      case 'completed':
      case 'closed':
        return 'This order is complete. Contact support if something is wrong.';
      case 'cancelled':
      case 'canceled':
        return 'This order was cancelled.';
      case 'declined':
        return 'This order was declined.';
      default:
        return 'This order can no longer be changed.';
    }
  }

  /// What the customer still owes. The server exposes paid/outstanding
  /// only on a separate payments endpoint, so bookings list screens
  /// derive it from the status they already have.
  bool get fullyPaid => paymentStatus == 'paid';
  bool get partiallyPaid => paymentStatus == 'partial';

  /// The assigned provider has ACCEPTED the job — i.e. the booking has moved
  /// past `pending`/`assigned` (admin picked a provider but they haven't
  /// accepted yet). Only from this point is the provider's profile shown to
  /// the citizen. Mirrors the backend lifecycle in homeservice.go.
  bool get providerAccepted {
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'on_the_way':
      case 'arrived':
      case 'in_progress':
      case 'completed':
      case 'closed':
        return true;
      default:
        return false; // pending, assigned, cancelled, declined
    }
  }

  /// Whether citizen ↔ provider chat should be open. It opens once the
  /// provider accepts and closes again when the job is finished & paid
  /// (or the booking is cancelled/declined/closed).
  bool get chatOpen {
    if (!providerAccepted) return false; // pending / assigned
    switch (status.toLowerCase()) {
      case 'cancelled':
      case 'canceled':
      case 'declined':
      case 'closed':
        return false;
      case 'completed':
        return !fullyPaid; // done — chat closes once fully paid
      default:
        return true; // accepted / on_the_way / arrived / in_progress
    }
  }

  factory ServiceBooking.fromMap(Map<String, dynamic> j) {
    final cat = j['category'] is Map ? j['category'] as Map : const {};
    final sub = j['sub_service'] is Map ? j['sub_service'] as Map : const {};
    final itemsRaw = j['items'] is List ? j['items'] as List : const [];
    final extrasRaw =
        j['extra_items'] is List ? j['extra_items'] as List : const [];
    final catNamesRaw =
        j['category_names'] is List ? j['category_names'] as List : const [];
    final prov = j['provider'] is Map ? j['provider'] as Map : null;
    final locUpdated = _str(j['location_updated_at']);
    final sched = _str(j['scheduled_at']);
    final created = _str(j['created_at']);
    return ServiceBooking(
      id: _str(j['id']),
      categoryId: _str(j['category_id']),
      subServiceId: _str(j['sub_service_id']),
      address: _str(j['address']),
      timeSlot: _str(j['time_slot']),
      status: _str(j['status']),
      amount: _int(j['amount']),
      subtotal: _int(j['subtotal']),
      vatRate: _int(j['vat_rate']),
      vatAmount: _int(j['vat_amount']),
      paymentMethod: _str(j['payment_method']),
      paymentStatus: _str(j['payment_status']),
      invoiceNo: _str(j['invoice_no']),
      joinCode: _str(j['join_code']),
      categoryName: _str(cat['name']),
      subServiceName: _str(sub['name']),
      items: _stableOrder(
        itemsRaw
            .whereType<Map>()
            .map((e) => ServiceBookingItem.fromMap(e.cast<String, dynamic>()))
            .toList(),
        (i) => i.createdAt,
        (i) => i.id,
      ),
      extraItems: _stableOrder(
        extrasRaw
            .whereType<Map>()
            .map((e) =>
                ServiceBookingExtraItem.fromMap(e.cast<String, dynamic>()))
            .toList(),
        (i) => i.createdAt,
        (i) => i.id,
      ),
      baseAmount: _int(j['base_amount']),
      promoDiscount: _int(j['promo_discount']),
      promoCode: _str(j['promo_code']),
      adminDiscountAmount: _int(j['admin_discount_amount']),
      adminDiscountByName: _str(j['admin_discount_by_name']),
      itemVatAmount: _int(j['item_vat_amount']),
      roundOffAmount: _int(j['round_off_amount']),
      showVatBreakdown: j['show_vat_breakdown'] == null
          ? true
          : j['show_vat_breakdown'] == true,
      settled: _str(j['settled_at']).isNotEmpty,
      servicesSummary: _str(j['services_summary']),
      categoryNames:
          catNamesRaw.map((e) => _str(e)).where((s) => s.isNotEmpty).toList(),
      isMultiCategory: j['is_multi_category'] == true,
      notes: _str(j['notes']),
      provider: prov == null
          ? null
          : ServiceBookingProvider.fromMap(prov.cast<String, dynamic>()),
      providerLat: _dbl(j['provider_lat']),
      providerLng: _dbl(j['provider_lng']),
      locationUpdatedAt:
          locUpdated.isEmpty ? null : DateTime.tryParse(locUpdated),
      scheduledAt: sched.isEmpty ? null : DateTime.tryParse(sched),
      createdAt: created.isEmpty ? null : DateTime.tryParse(created),
    );
  }

  static ServiceBooking fromResponse(dynamic src) =>
      ServiceBooking.fromMap((_data(src) as Map).cast<String, dynamic>());

  static List<ServiceBooking> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceBooking.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Payment ledger / outstanding balance ───────────────────────────
//
// The booking response itself only carries a categorical payment_status
// (paid|partial|unpaid|refunded) — no numeric paid-so-far figure. This
// wraps GET .../bookings/:id/payments, the one endpoint that actually
// computes "how much is still owed" (server-side, from the full payment
// ledger — cash the provider collected, deposits, refunds, everything).
class ServicePaymentSummary {
  ServicePaymentSummary({
    required this.amount,
    required this.paidSoFar,
    required this.outstanding,
    this.discountTotal = 0,
    this.cashReceived = 0,
  });

  final double amount;

  /// Everything that has settled the invoice — money received PLUS any
  /// discount the provider/admin granted at payment time. Shown on its own
  /// it reads as though the customer paid the full amount, so the invoice
  /// uses [discountTotal] and [cashReceived] instead:
  ///   cashReceived + discountTotal = paidSoFar
  final double paidSoFar;
  final double outstanding;

  /// Forgiven at payment time (provider at cash collection, or an admin).
  /// Unlike a promo code this never changes the invoice total — it reduces
  /// what the customer actually hands over.
  final double discountTotal;
  final double cashReceived;

  bool get hasOutstanding => outstanding > 0.005;
  bool get hasDiscount => discountTotal > 0.005;

  static ServicePaymentSummary fromResponse(dynamic src) {
    final d = (_data(src) as Map).cast<String, dynamic>();
    double asDouble(dynamic v) => (v as num?)?.toDouble() ?? 0.0;
    final paid = asDouble(d['paid_so_far']);
    return ServicePaymentSummary(
      amount: asDouble(d['amount']),
      paidSoFar: paid,
      outstanding: asDouble(d['outstanding']),
      discountTotal: asDouble(d['discount_total']),
      // Older responses (and the pay-online path) omit cash_received —
      // fall back to the full settled figure rather than showing zero.
      cashReceived:
          d['cash_received'] == null ? paid : asDouble(d['cash_received']),
    );
  }
}

// ── Timeline ────────────────────────────────────────────────────────
class ServiceTimelineEntry {
  ServiceTimelineEntry({
    required this.status,
    required this.actorRole,
    required this.note,
    this.createdAt,
    this.lat,
    this.lng,
  });
  final String status;
  final String actorRole;
  final String note;
  final DateTime? createdAt;
  final double? lat;
  final double? lng;

  String get timeLabel {
    final dt = createdAt?.toLocal();
    return dt == null ? '' : DateFormat('d MMM · h:mm a').format(dt);
  }

  String get statusLabel {
    if (status.isEmpty) return '';
    return status[0].toUpperCase() + status.substring(1).replaceAll('_', ' ');
  }

  factory ServiceTimelineEntry.fromMap(Map<String, dynamic> j) {
    final created = _str(j['created_at']);
    return ServiceTimelineEntry(
      status: _str(j['status']),
      actorRole: _str(j['actor_role']),
      note: _str(j['note']),
      createdAt: created.isEmpty ? null : DateTime.tryParse(created),
      lat: _dbl(j['lat']),
      lng: _dbl(j['lng']),
    );
  }

  static List<ServiceTimelineEntry> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceTimelineEntry.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Chat ────────────────────────────────────────────────────────────
class ServiceChatMessage {
  ServiceChatMessage({
    required this.id,
    required this.senderId,
    required this.message,
    required this.senderName,
    this.createdAt,
  });
  final String id;
  final String senderId;
  final String message;
  final String senderName;
  final DateTime? createdAt;

  String get timeLabel {
    final dt = createdAt?.toLocal();
    return dt == null ? '' : DateFormat('h:mm a').format(dt);
  }

  factory ServiceChatMessage.fromMap(Map<String, dynamic> j) {
    final sender = j['sender'] is Map ? j['sender'] as Map : const {};
    final profile =
        sender['profile'] is Map ? sender['profile'] as Map : const {};
    final created = _str(j['created_at']);
    return ServiceChatMessage(
      id: _str(j['id']),
      senderId: _str(j['sender_id']),
      message: _str(j['message']),
      senderName: _str(profile['full_name']),
      createdAt: created.isEmpty ? null : DateTime.tryParse(created),
    );
  }

  static List<ServiceChatMessage> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ServiceChatMessage.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}

// ── Provider's own dashboard (GET /services/provider/dashboard) ─────
class ProviderDashboardSummary {
  ProviderDashboardSummary({
    required this.fullName,
    required this.photoUrl,
    required this.rating,
    required this.ratingCount,
    required this.totalJobs,
    required this.isAvailable,
    required this.applicationStatus,
    required this.balance,
    required this.pending,
    required this.withdrawn,
    required this.jobCounts,
  });

  final String fullName;
  final String photoUrl;
  final double rating;
  final int ratingCount;
  final int totalJobs;
  final bool isAvailable;
  final String applicationStatus;
  // Flattened from the `balance` object — only what the dashboard card
  // shows today; the fuller ProviderBalance breakdown (settled/awaiting/
  // withdrawal ledgers) is out of scope until earnings/withdrawals go real.
  final double balance;
  final double pending;
  final double withdrawn;
  final Map<String, int> jobCounts;

  String get balanceLabel => '৳${balance.toStringAsFixed(0)}';
  String get pendingLabel => '৳${pending.toStringAsFixed(0)}';
  String get withdrawnLabel => '৳${withdrawn.toStringAsFixed(0)}';
  String get ratingLabel => rating.toStringAsFixed(1);
  int get jobsInProgress =>
      (jobCounts['on_the_way'] ?? 0) + (jobCounts['in_progress'] ?? 0);

  factory ProviderDashboardSummary.fromMap(Map<String, dynamic> j) {
    final p = j['provider'] is Map
        ? (j['provider'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final bal = j['balance'] is Map
        ? (j['balance'] as Map).cast<String, dynamic>()
        : const <String, dynamic>{};
    final countsRaw =
        j['job_counts'] is Map ? j['job_counts'] as Map : const {};
    return ProviderDashboardSummary(
      fullName: _str(p['full_name']),
      photoUrl: _str(p['photo_url']),
      rating: _dbl(p['rating']) ?? 0,
      ratingCount: _int(p['rating_count']),
      totalJobs: _int(p['total_jobs']),
      isAvailable: p['is_available'] == true,
      applicationStatus: _str(p['application_status']),
      balance: _dbl(bal['available']) ?? 0,
      pending: _dbl(bal['pending_settlement_net']) ?? 0,
      withdrawn: _dbl(bal['lifetime_paid']) ?? 0,
      jobCounts: countsRaw.map((k, v) => MapEntry(_str(k), _int(v))),
    );
  }

  static ProviderDashboardSummary fromResponse(dynamic src) =>
      ProviderDashboardSummary.fromMap(
          (_data(src) as Map).cast<String, dynamic>());
}

// ── Provider's own job list row (GET /services/provider/jobs[/today]) ──
//
// The backend returns the full booking JSON plus a few provider-specific
// fields bolted on (my_status/my_amount/my_task_ids); this only parses what
// the job-card UI needs rather than duplicating all of ServiceBooking.
class ProviderJob {
  ProviderJob({
    required this.id,
    required this.title,
    required this.address,
    required this.status,
    required this.amount,
    required this.taskIds,
    this.scheduledAt,
  });

  final String id;
  final String title;
  final String address;
  final String
      status; // my_status: assigned|accepted|on_the_way|arrived|in_progress|completed
  final double amount; // my_amount
  // my_task_ids — empty means the whole booking is theirs (not a split order).
  final List<String> taskIds;
  final DateTime? scheduledAt;

  bool get isWholeBooking => taskIds.isEmpty;
  String get amountLabel => '৳${amount.toStringAsFixed(0)}';

  String get whenLabel {
    final dt = scheduledAt?.toLocal();
    return dt == null ? '' : DateFormat('d MMM, h:mm a').format(dt);
  }

  String get place =>
      [address, whenLabel].where((s) => s.isNotEmpty).join(' · ');

  /// The next status a provider can move this job to, following the
  /// backend's forward-only provider transitions (homeservice_extra_handler
  /// UpdateStatus) — null once there's nothing left to advance to from here.
  String? get nextStatus {
    const order = [
      'accepted',
      'on_the_way',
      'arrived',
      'in_progress',
      'completed',
    ];
    final i = order.indexOf(status);
    if (i == -1 || i == order.length - 1) return null;
    return order[i + 1];
  }

  factory ProviderJob.fromMap(Map<String, dynamic> j) {
    final cat = j['category'] is Map ? j['category'] as Map : const {};
    final sub = j['sub_service'] is Map ? j['sub_service'] as Map : const {};
    final summary = _str(j['services_summary']);
    final subName = _str(sub['name']);
    final catName = _str(cat['name']);
    final sched = _str(j['scheduled_at']);
    final taskIdsRaw =
        j['my_task_ids'] is List ? j['my_task_ids'] as List : const [];
    return ProviderJob(
      id: _str(j['id']),
      title: summary.isNotEmpty
          ? summary
          : (subName.isNotEmpty
              ? subName
              : (catName.isNotEmpty ? catName : 'Service')),
      address: _str(j['address']),
      status: _str(j['my_status']),
      amount: _dbl(j['my_amount']) ?? 0,
      taskIds:
          taskIdsRaw.map((e) => _str(e)).where((s) => s.isNotEmpty).toList(),
      scheduledAt: sched.isEmpty ? null : DateTime.tryParse(sched),
    );
  }

  static List<ProviderJob> listFromResponse(dynamic src) {
    final d = _data(src);
    final list = d is List ? d : const [];
    return list
        .whereType<Map>()
        .map((e) => ProviderJob.fromMap(e.cast<String, dynamic>()))
        .toList();
  }
}
