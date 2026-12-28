import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'config.dart';

const _uuid = Uuid();
String newClientRef() => _uuid.v4();

String get _uid => db.auth.currentUser!.id;

// =====================================================================
// الكتالوج: الأقسام، المناطق، المحلات، المنتجات، العروض
// =====================================================================
class CatalogApi {
  /// مقدمو الخدمة المعتمدون المناسبون لخدمة معيّنة
  Future<List<Merchant>> providersForService(String serviceId) async {
    final r = await db.rpc('providers_for_service', params: {'p_service_id': serviceId}) as List;
    return [for (final e in r) Merchant.fromJson(e as Json)];
  }

  /// طلب عام: الزبون يرسل التفاصيل حسب الخدمة لمقدم مناسب
  Future<ServiceRequest> createServiceRequest(String serviceId, String providerId, Map<String, dynamic> payload, {String? clientRequestId}) async =>
      ServiceRequest.fromJson((await db.rpc('svc_create_request', params: {
        'p_service_id': serviceId,
        'p_provider_id': providerId,
        'p_payload': payload,
        'p_client_request_id': clientRequestId ?? _uuid.v4(),
      })) as Json);

  /// أصحاب الملاعب المعتمدون (لاختيار الملعب)
  Future<List<Merchant>> pitchOwners() async {
    final r = await db.from('merchants').select().eq('business_type', 'pitch_owner').eq('status', 'approved').order('name');
    return r.map(Merchant.fromJson).toList();
  }

  /// الملاعب المفعّلة لمحل معتمد (RLS تضمن أن الملعب معتمد ومفعّل)
  Future<List<Pitch>> pitchesOf(String merchantId) async {
    final r = await db.from('pitches').select().eq('merchant_id', merchantId).eq('is_active', true).order('name_ar');
    return r.map(Pitch.fromJson).toList();
  }

  /// الأوقات المحجوزة (مقبولة فقط) ليوم معيّن بتوقيت بغداد
  Future<List<({DateTime start, DateTime end})>> pitchBusySlots(String pitchId, DateTime day) async {
    final d = '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final r = await db.rpc('pitch_busy_slots', params: {'p_pitch_id': pitchId, 'p_day': d}) as List;
    return [
      for (final e in r) (start: DateTime.parse((e as Json)['starts_at'] as String).toLocal(), end: DateTime.parse(e['ends_at'] as String).toLocal()),
    ];
  }

  /// يطلب حجز ملعب. نفس [clientRequestId] لا يكرر الطلب.
  Future<ServiceRequest> bookPitch(String pitchId, DateTime start, int minutes, {String? clientRequestId}) async =>
      ServiceRequest.fromJson((await db.rpc('pitch_book_request', params: {
        'p_pitch_id': pitchId,
        'p_starts_at': start.toUtc().toIso8601String(),
        'p_minutes': minutes,
        'p_client_request_id': clientRequestId ?? _uuid.v4(),
      })) as Json);

  /// حجوزات الزبون وطلباته
  Future<List<ServiceRequest>> myServiceRequests() async {
    final r = await db.from('service_requests').select().order('created_at', ascending: false).limit(100);
    return r.map(ServiceRequest.fromJson).toList();
  }

  Future<ServiceRequest> cancelServiceRequest(String id, String reason) async =>
      ServiceRequest.fromJson((await db.rpc('service_cancel', params: {'p_request_id': id, 'p_reason': reason})) as Json);

  Future<void> rateServiceRequest(String id, int rating, String comment) =>
      db.rpc('service_rate', params: {'p_request_id': id, 'p_rating': rating, 'p_comment': comment});

  /// كتالوج «اكتشف خدمات واصل»: التصنيفات + الخدمات المفعّلة للزبون (الإدارة ترى الكل بحكم RLS)
  Future<({List<ServiceGroup> groups, List<ServiceItem> services})> servicesCatalog() async {
    final g = await db.from('service_groups').select().eq('is_active', true).order('sort_order');
    final sv = await db.from('services').select().order('sort_order');
    return (
      groups: g.map(ServiceGroup.fromJson).toList(),
      services: sv.map(ServiceItem.fromJson).toList(),
    );
  }

  Future<SearchResult> searchServices(String query) async =>
      SearchResult.fromJson((await db.rpc('search_services', params: {'p_query': query})) as Json);

  const CatalogApi();

  Future<List<MerchantCategory>> categories() async {
    final r = await db.from('merchant_categories').select().eq('is_active', true).order('sort', ascending: true);
    return r.map(MerchantCategory.fromJson).toList();
  }

  Future<List<ServiceArea>> areas() async {
    final r = await db.from('service_areas').select().order('name', ascending: true);
    return r.map(ServiceArea.fromJson).toList();
  }

  /// أسباب إلغاء الرحلة لطرف معيّن (customer أو driver)
  Future<List<CancelReason>> cancelReasons(String party) async {
    final r = await db.from('cancel_reasons').select().eq('party', party).eq('is_active', true).order('sort', ascending: true);
    return r.map(CancelReason.fromJson).toList();
  }

  /// الإيقافات النشطة للحساب الحالي (بوقت انتهاء من الخادم)
  Future<List<UserRestriction>> myRestrictions() async {
    final r = await db.rpc('my_restrictions') as List;
    return r.map((e) => UserRestriction.fromJson(e as Json)).toList();
  }

  /// عروض حقيقية: منتجات متوفرة لمطاعم معتمدة سعرها الحالي أقل من سعرها قبل الخصم.
  /// إذا حُدّدت منطقة تُعرض عروض مطاعمها فقط. الأكبر خصماً أولاً.
  Future<List<(Product, Merchant)>> offers({String? areaId, int limit = 20}) async {
    var q = db
        .from('products')
        .select('*, product_images(url, sort), merchants!inner(*)')
        .not('compare_at_price', 'is', null)
        .eq('is_available', true)
        .eq('merchants.status', 'approved');
    if (areaId != null) q = q.eq('merchants.area_id', areaId);
    final rows = await q.limit(200);
    final list = <(Product, Merchant)>[];
    for (final r in rows) {
      final p = Product.fromJson(r);
      if (!p.isOnOffer) continue;
      list.add((p, Merchant.fromJson(r['merchants'] as Json)));
    }
    list.sort((a, b) => b.$1.discountPercent.compareTo(a.$1.discountPercent));
    return list.take(limit).toList();
  }

  /// الأنشطة المفعّلة (للتسجيل واختيار النشاط)
  Future<List<BusinessActivity>> businessActivities() async {
    final r = await db.from('business_activities').select().eq('is_active', true).order('sort', ascending: true);
    return r.map(BusinessActivity.fromJson).toList();
  }

  Future<List<Merchant>> merchants({String? categoryId, String? areaId, String? search, int limit = 100}) async {
    var q = db.from('merchants').select().eq('status', 'approved');
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (areaId != null) q = q.eq('area_id', areaId);
    if (search != null && search.trim().isNotEmpty) q = q.ilike('name', '%${search.trim()}%');
    final r = await q.order('order_count', ascending: false).limit(limit);
    return r.map(Merchant.fromJson).toList();
  }

  Future<Merchant?> merchant(String id) async {
    final r = await db.from('merchants').select().eq('id', id).maybeSingle();
    return r == null ? null : Merchant.fromJson(r);
  }

  Future<List<ProductCategory>> productCategories(String merchantId) async {
    final r = await db.from('product_categories').select().eq('merchant_id', merchantId).order('sort', ascending: true).order('name', ascending: true);
    return r.map(ProductCategory.fromJson).toList();
  }

  Future<List<Product>> products(String merchantId, {bool onlyAvailable = false}) async {
    var q = db.from('products').select('*, product_images(url, sort)').eq('merchant_id', merchantId);
    if (onlyAvailable) q = q.eq('is_available', true);
    final r = await q.order('sort', ascending: true).order('name', ascending: true);
    return r.map(Product.fromJson).toList();
  }

  // ---------- فيديوهات المطاعم ----------
  /// آخر فيديوهات المطاعم المعتمدة (RLS تخفي المخفي وغير المعتمد)
  Future<List<MerchantVideo>> videoFeed({int limit = 40}) async {
    final r = await db.from('merchant_videos').select('*, merchants!inner(*)').eq('is_hidden', false).order('created_at', ascending: false).limit(limit);
    return r.map(MerchantVideo.fromJson).toList();
  }

  /// فيديوهات محل واحد
  Future<List<MerchantVideo>> videosOf(String merchantId) async {
    final r = await db.from('merchant_videos').select('*, merchants!inner(*)').eq('merchant_id', merchantId).eq('is_hidden', false).order('created_at', ascending: false);
    return r.map(MerchantVideo.fromJson).toList();
  }

  /// مشاهدة (للعداد عند صاحب المطعم). الأخطاء تنهمل.
  Future<void> recordVideoView(String id) async {
    try {
      await db.rpc('record_video_view', params: {'p_id': id});
    } catch (_) {}
  }

  /// بحث شامل: محلات + منتجات بالاسم (فقط المعتمد يظهر بسبب RLS)
  Future<({List<Merchant> merchants, List<(Product, Merchant)> products})> search(String text) async {
    final t = text.trim();
    if (t.isEmpty) return (merchants: <Merchant>[], products: <(Product, Merchant)>[]);
    final ms = await merchants(search: t, limit: 20);
    final pr = await db
        .from('products')
        .select('*, product_images(url, sort), merchants!inner(*)')
        .ilike('name', '%$t%')
        .eq('is_available', true)
        .eq('merchants.status', 'approved')
        .limit(30);
    return (
      merchants: ms,
      products: pr.map((j) => (Product.fromJson(j), Merchant.fromJson(j['merchants'] as Json))).toList(),
    );
  }

  Future<List<Promotion>> activePromotions() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final r = await db.from('promotions').select().eq('is_active', true).lte('starts_at', now).gte('ends_at', now).order('starts_at', ascending: false);
    return r.map(Promotion.fromJson).toList();
  }

  Future<List<HomeService>> homeServices() async {
    final r = await db.from('home_services').select().eq('is_active', true).order('sort', ascending: true);
    return r.map(HomeService.fromJson).toList();
  }

  Future<List<Merchant>> providersFor(String serviceId) async {
    final r = await db.from('merchant_services').select('merchants!inner(*)').eq('service_id', serviceId).eq('merchants.status', 'approved');
    return r.map((e) => Merchant.fromJson(e['merchants'] as Json)).toList();
  }

  Future<Map<String, dynamic>> settings() async {
    final r = await db.from('app_settings').select();
    return {for (final e in r) e['key'] as String: e['value']};
  }
}

// =====================================================================
// المستهلك: العناوين، المفضلة، الطلبات، الرحلات، المهام، الخدمات
// =====================================================================
class CustomerApi {
  const CustomerApi();

  // ---------- العناوين ----------
  Future<List<Address>> addresses() async {
    final r = await db.from('addresses').select().eq('user_id', _uid).order('is_default', ascending: false).order('created_at', ascending: true);
    return r.map(Address.fromJson).toList();
  }

  Future<Address> saveAddress({String? id, required String label, required String details, required String landmark, required double lat, required double lng, bool isDefault = false}) async {
    if (isDefault) await db.from('addresses').update({'is_default': false}).eq('user_id', _uid);
    final data = {'user_id': _uid, 'label': label, 'details': details, 'landmark': landmark, 'lat': lat, 'lng': lng, 'is_default': isDefault};
    final r = id == null
        ? await db.from('addresses').insert(data).select().single()
        : await db.from('addresses').update(data).eq('id', id).select().single();
    return Address.fromJson(r);
  }

  Future<void> deleteAddress(String id) => db.from('addresses').delete().eq('id', id);

  // ---------- المفضلة ----------
  Future<Set<String>> favoriteIds() async {
    final r = await db.from('favorites').select('merchant_id').eq('user_id', _uid);
    return r.map((e) => e['merchant_id'] as String).toSet();
  }

  Future<List<Merchant>> favoriteMerchants() async {
    final r = await db.from('favorites').select('merchants(*)').eq('user_id', _uid).order('created_at', ascending: false);
    return r.where((e) => e['merchants'] != null).map((e) => Merchant.fromJson(e['merchants'] as Json)).toList();
  }

  Future<void> setFavorite(String merchantId, bool fav) async {
    if (fav) {
      await db.from('favorites').upsert({'user_id': _uid, 'merchant_id': merchantId});
    } else {
      await db.from('favorites').delete().eq('user_id', _uid).eq('merchant_id', merchantId);
    }
  }

  // ---------- الطلبات ----------
  static const orderSelect = '*, order_items(*), merchants(name, logo_url, lat, lng)';

  Future<Order> placeOrder({required String merchantId, required String addressId, required List<Map<String, dynamic>> items, required String note, required String clientRef}) async {
    final r = await db.rpc('place_order', params: {
      'p_merchant_id': merchantId,
      'p_address_id': addressId,
      'p_items': items,
      'p_note': note,
      'p_client_ref': clientRef,
    });
    return order((r as Json)['id'] as String);
  }

  Future<Order> order(String id) async => Order.fromJson(await db.from('orders').select(orderSelect).eq('id', id).single());

  Future<List<Order>> myOrders({int limit = 50}) async {
    final r = await db.from('orders').select(orderSelect).eq('customer_id', _uid).order('created_at', ascending: false).limit(limit);
    return r.map(Order.fromJson).toList();
  }

  /// تحديثات الطلب لحظياً (حالة + موقع المندوب)
  Stream<Json?> watchOrderRow(String id) =>
      db.from('orders').stream(primaryKey: ['id']).eq('id', id).map((rows) => rows.isEmpty ? null : rows.first);

  Future<List<OrderStatusEvent>> orderHistory(String id) async {
    final r = await db.from('order_status_history').select().eq('order_id', id).order('created_at', ascending: true);
    return r.map(OrderStatusEvent.fromJson).toList();
  }

  Future<void> cancelOrder(String id) => db.rpc('customer_cancel_order', params: {'p_order_id': id});

  Future<void> rateOrder(String id, int rating, String comment) =>
      db.rpc('rate_order', params: {'p_order_id': id, 'p_rating': rating, 'p_comment': comment});

  // ---------- الرحلات ----------
  Future<({double distanceKm, int fare})> estimate(String service, double fLat, double fLng, double tLat, double tLng) async {
    final r = await db.rpc('estimate_fare', params: {'p_service': service, 'p_from_lat': fLat, 'p_from_lng': fLng, 'p_to_lat': tLat, 'p_to_lng': tLng}) as Json;
    return (distanceKm: (r['distance_km'] as num).toDouble(), fare: (r['fare'] as num).toInt());
  }

  Future<Ride> requestRide({required VehicleType vehicle, required String pickupText, required double pLat, required double pLng, required String dropoffText, required double dLat, required double dLng}) async {
    final r = await db.rpc('request_ride', params: {
      'p_vehicle': vehicle.name,
      'p_pickup_text': pickupText,
      'p_pickup_lat': pLat,
      'p_pickup_lng': pLng,
      'p_dropoff_text': dropoffText,
      'p_dropoff_lat': dLat,
      'p_dropoff_lng': dLng,
    });
    return Ride.fromJson(r as Json);
  }

  Future<List<Ride>> myRides() async {
    final r = await db.from('rides').select().eq('customer_id', _uid).order('created_at', ascending: false).limit(50);
    return r.map(Ride.fromJson).toList();
  }

  Stream<Ride?> watchRide(String id) =>
      db.from('rides').stream(primaryKey: ['id']).eq('id', id).map((rows) => rows.isEmpty ? null : Ride.fromJson(rows.first));

  /// إلغاء الرحلة مع سبب إلزامي (والملاحظة إذا كان السبب "سبب آخر")
  Future<void> cancelRide(String id, String reason, String note) =>
      db.rpc('cancel_ride', params: {'p_ride_id': id, 'p_reason': reason, 'p_note': note});

  // ---------- المندوب وتوصيل الأغراض ----------
  Future<DeliveryTask> createErrand({
    required TaskKind kind,
    required String pickupText,
    required double pLat,
    required double pLng,
    required String dropoffText,
    required double dLat,
    required double dLng,
    required String itemType,
    required String description,
    required String recipientPhone,
    required String notes,
  }) async {
    final r = await db.rpc('create_errand', params: {
      'p_kind': kind.name,
      'p_pickup_text': pickupText,
      'p_pickup_lat': pLat,
      'p_pickup_lng': pLng,
      'p_dropoff_text': dropoffText,
      'p_dropoff_lat': dLat,
      'p_dropoff_lng': dLng,
      'p_item_type': itemType,
      'p_description': description,
      'p_recipient_phone': recipientPhone,
      'p_notes': notes,
    });
    return DeliveryTask.fromJson(r as Json);
  }

  Future<List<DeliveryTask>> myErrands() async {
    final r = await db.from('delivery_tasks').select().eq('customer_id', _uid).neq('kind', 'order').order('created_at', ascending: false).limit(50);
    return r.map(DeliveryTask.fromJson).toList();
  }

  Stream<DeliveryTask?> watchTask(String id) =>
      db.from('delivery_tasks').stream(primaryKey: ['id']).eq('id', id).map((rows) => rows.isEmpty ? null : DeliveryTask.fromJson(rows.first));

  Future<void> cancelErrand(String id) => db.rpc('customer_cancel_errand', params: {'p_task_id': id});

  // ---------- الخدمات المنزلية ----------
  Future<ServiceBooking> bookService({
    required String serviceId,
    required String providerId,
    required String addressText,
    required double lat,
    required double lng,
    required String description,
    required List<String> photoUrls,
    required DateTime preferredTime,
  }) async {
    final r = await db.rpc('book_service', params: {
      'p_service_id': serviceId,
      'p_provider_id': providerId,
      'p_address_text': addressText,
      'p_lat': lat,
      'p_lng': lng,
      'p_description': description,
      'p_photo_urls': photoUrls,
      'p_preferred_time': preferredTime.toUtc().toIso8601String(),
    });
    return ServiceBooking.fromJson(r as Json);
  }

  static const bookingSelect = '*, home_services(name), merchants(name, phone)';

  Future<List<ServiceBooking>> myBookings() async {
    final r = await db.from('service_bookings').select(bookingSelect).eq('customer_id', _uid).order('created_at', ascending: false).limit(50);
    return r.map(ServiceBooking.fromJson).toList();
  }

  Future<void> cancelBooking(String id) => db.rpc('customer_cancel_booking', params: {'p_booking_id': id});

  // ---------- الإشعارات ----------
  Stream<List<AppNotification>> watchNotifications() => db
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid)
      .order('created_at')
      .limit(50)
      .map((rows) => rows.map(AppNotification.fromJson).toList());

  Future<void> markAllRead() => db.from('notifications').update({'is_read': true}).eq('user_id', _uid).eq('is_read', false);
}

// =====================================================================
// التاجر
// =====================================================================
class MerchantApi {
  /// صاحب الحساب يختار نشاطه (ممنوع إذا عنده طلبات مفتوحة)
  Future<Merchant> setBusinessType(String merchantId, String type) async =>
      Merchant.fromJson((await db.rpc('merchant_set_business_type', params: {'p_merchant_id': merchantId, 'p_type': type})) as Json);

  /// مقدم الخدمة يحدد السعر قبل القبول
  Future<ServiceRequest> setRequestAmount(String requestId, int amount) async =>
      ServiceRequest.fromJson((await db.rpc('service_set_amount', params: {'p_request_id': requestId, 'p_amount': amount})) as Json);

  /// ملاعب هذا المحل (كل الحالات)، لصاحب المحل
  Future<List<Pitch>> myPitches(String merchantId) async {
    final r = await db.from('pitches').select().eq('merchant_id', merchantId).order('name_ar');
    return r.map(Pitch.fromJson).toList();
  }

  Future<Pitch> savePitch({
    String? id,
    required String merchantId,
    required String name,
    required String description,
    required int pricePerHour,
    required int minMinutes,
    required int openHour,
    required int closeHour,
    required int cancelBeforeHours,
    required String cancellationPolicy,
    required bool isActive,
  }) async =>
      Pitch.fromJson((await db.rpc('upsert_pitch', params: {
        'p_id': id ?? _uuid.v4(),
        'p_merchant_id': merchantId,
        'p_name': name,
        'p_description': description,
        'p_price_per_hour': pricePerHour,
        'p_min_minutes': minMinutes,
        'p_open_hour': openHour,
        'p_close_hour': closeHour,
        'p_cancel_before_hours': cancelBeforeHours,
        'p_cancellation_policy': cancellationPolicy,
        'p_is_active': isActive,
      })) as Json);

  /// طلبات محل مقدم الخدمة (الحالة كلها)
  Future<List<ServiceRequest>> providerRequests(String merchantId) async {
    final r = await db.from('service_requests').select().eq('provider_id', merchantId).order('created_at', ascending: false).limit(200);
    return r.map(ServiceRequest.fromJson).toList();
  }

  Future<ServiceRequest> respondServiceRequest(String id, {required bool accept, String reason = ''}) async =>
      ServiceRequest.fromJson((await db.rpc('service_respond', params: {'p_request_id': id, 'p_accept': accept, 'p_reason': reason})) as Json);

  Future<ServiceRequest> setServiceRequestStatus(String id, String status) async =>
      ServiceRequest.fromJson((await db.rpc('service_set_status', params: {'p_request_id': id, 'p_to': status})) as Json);

  const MerchantApi();

  // ---------- فيديوهات المحل ----------
  Future<List<MerchantVideo>> myVideos(String merchantId) async {
    final r = await db.from('merchant_videos').select().eq('merchant_id', merchantId).order('created_at', ascending: false);
    return r.map(MerchantVideo.fromJson).toList();
  }

  /// ينشر فيديو بعد رفع الملف بـ [MediaApi.uploadVideo]. إذا فشل النشر ينمسح الملف.
  Future<MerchantVideo> addVideo(String merchantId, String path, {String caption = '', String? productId, int? durationSec}) async {
    try {
      final r = await db.rpc('merchant_add_video', params: {
        'p_merchant_id': merchantId,
        'p_path': path,
        'p_caption': caption,
        'p_product_id': productId,
        'p_duration_sec': durationSec,
      });
      return MerchantVideo.fromJson(r as Json);
    } catch (_) {
      await mediaApi.remove(path);
      rethrow;
    }
  }

  Future<MerchantVideo> updateVideo(String id, {required String caption, String? productId}) async =>
      MerchantVideo.fromJson(await db.rpc('merchant_update_video', params: {'p_id': id, 'p_caption': caption, 'p_product_id': productId}) as Json);

  /// يحذف الفيديو وملفه
  Future<void> deleteVideo(String id) async {
    final path = await db.rpc('merchant_delete_video', params: {'p_id': id}) as String?;
    if (path != null) await mediaApi.remove(path);
  }

  Future<List<Merchant>> myMerchants() async {
    final r = await db.from('merchants').select().eq('owner_id', _uid).order('name', ascending: true);
    return r.map(Merchant.fromJson).toList();
  }

  Stream<List<Order>> watchOrders(String merchantId) => db
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('merchant_id', merchantId)
      .order('created_at')
      .limit(200)
      .map((rows) => rows.map(Order.fromJson).toList());

  Future<List<OrderItem>> orderItems(String orderId) async {
    final r = await db.from('order_items').select().eq('order_id', orderId);
    return r.map(OrderItem.fromJson).toList();
  }

  Future<void> setOrderStatus(String orderId, OrderStatus status, {String? reason}) =>
      db.rpc('merchant_set_order_status', params: {'p_order_id': orderId, 'p_status': orderStatusDb(status), 'p_reason': reason});

  Future<Map<String, dynamic>> stats(String merchantId) async =>
      (await db.rpc('merchant_stats', params: {'p_merchant_id': merchantId})) as Json;

  /// عمولة واصل على المحل: النسبة، مستحق الشهر، المتبقي، والدفعات
  Future<Map<String, dynamic>> commission(String merchantId) async =>
      (await db.rpc('merchant_commission_summary', params: {'p_merchant_id': merchantId})) as Json;

  Future<void> updateProfile(String merchantId, {String? description, String? phone, Map<String, DayHours>? hours, bool? accepting, int? prepMinutes, String? logoUrl, String? coverUrl}) =>
      db.rpc('merchant_update_profile', params: {
        'p_merchant_id': merchantId,
        'p_description': description,
        'p_phone': phone,
        'p_working_hours': hours?.map((k, v) => MapEntry(k, v.toJson())),
        'p_is_accepting': accepting,
        'p_prep_minutes': prepMinutes,
        'p_logo_url': logoUrl,
        'p_cover_url': coverUrl,
      });

  // ---------- المنتجات ----------
  Future<ProductCategory> addCategory(String merchantId, String name) async =>
      ProductCategory.fromJson(await db.from('product_categories').insert({'merchant_id': merchantId, 'name': name.trim()}).select().single());

  Future<void> deleteCategory(String id) => db.from('product_categories').delete().eq('id', id);

  Future<Product> saveProduct({
    String? id,
    required String merchantId,
    String? categoryId,
    required String name,
    required String description,
    required int price,
    required bool isAvailable,
    int? stock,
    String? imageUrl,
    int? compareAtPrice,
  }) async {
    final data = {
      'merchant_id': merchantId,
      'category_id': categoryId,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'is_available': isAvailable,
      'stock': stock,
      'compare_at_price': compareAtPrice,
    };
    final row = id == null
        ? await db.from('products').insert(data).select().single()
        : await db.from('products').update(data).eq('id', id).select().single();
    final pid = row['id'] as String;
    if (imageUrl != null) {
      await db.from('product_images').delete().eq('product_id', pid);
      await db.from('product_images').insert({'product_id': pid, 'url': imageUrl, 'sort': 0});
    }
    return Product.fromJson(await db.from('products').select('*, product_images(url, sort)').eq('id', pid).single());
  }

  Future<void> setAvailability(String productId, bool available) =>
      db.from('products').update({'is_available': available}).eq('id', productId);

  Future<void> deleteProduct(String id) => db.from('products').delete().eq('id', id);

  // ---------- الخدمات المنزلية (مقدّم الخدمة) ----------
  Stream<List<ServiceBooking>> watchBookings(String merchantId) => db
      .from('service_bookings')
      .stream(primaryKey: ['id'])
      .eq('provider_id', merchantId)
      .order('created_at')
      .map((rows) => rows.map(ServiceBooking.fromJson).toList());

  Future<void> updateBooking(String id, BookingStatus status, {String? note}) =>
      db.rpc('provider_update_booking', params: {'p_booking_id': id, 'p_status': bookingStatusDb(status), 'p_note': note});
}

// =====================================================================
// السائق / المندوب
// =====================================================================
class DriverApi {
  const DriverApi();

  Future<Driver?> me() async {
    final r = await db.from('drivers').select('*, vehicles(*)').eq('id', _uid).maybeSingle();
    return r == null ? null : Driver.fromJson(r);
  }

  Future<Driver> setAvailable(bool available, {double? lat, double? lng}) async =>
      Driver.fromJson(await db.rpc('driver_set_available', params: {'p_available': available, 'p_lat': lat, 'p_lng': lng}) as Json);

  Future<void> updateLocation(double lat, double lng) => db.rpc('driver_update_location', params: {'p_lat': lat, 'p_lng': lng});

  /// المهام: RLS ترجّع المتاحة لنوع مركبتي + مهامي
  Stream<List<DeliveryTask>> watchTasks() => db
      .from('delivery_tasks')
      .stream(primaryKey: ['id'])
      .order('created_at')
      .limit(100)
      .map((rows) => rows.map(DeliveryTask.fromJson).toList());

  Stream<List<Ride>> watchRides() => db
      .from('rides')
      .stream(primaryKey: ['id'])
      .order('created_at')
      .limit(100)
      .map((rows) => rows.map(Ride.fromJson).toList());

  Future<void> acceptTask(String id) => db.rpc('driver_accept_task', params: {'p_task_id': id});
  Future<void> releaseTask(String id) => db.rpc('driver_release_task', params: {'p_task_id': id});
  Future<void> updateTask(String id, TaskStatus s) => db.rpc('driver_update_task', params: {'p_task_id': id, 'p_status': taskStatusDb(s)});
  Future<void> acceptRide(String id) => db.rpc('driver_accept_ride', params: {'p_ride_id': id});

  /// حساب الكابتن: المستحق لواصل، الأرباح، الأداء، وسجل الحركات
  Future<CaptainStatement> account() async => CaptainStatement.fromJson((await db.rpc('driver_account')) as Json);

  /// محفظتي: النقد المحصّل من الطلبات من آخر تصفير، والحد (migration 0023)
  Future<DriverWallet> wallet() async => DriverWallet.fromJson((await db.rpc('driver_wallet')) as Json);

  Future<void> updateRide(String id, RideStatus s) => db.rpc('driver_update_ride', params: {'p_ride_id': id, 'p_status': rideStatusDb(s)});
  /// إلغاء السائق للرحلة المعيّنة له مع سبب إلزامي
  Future<void> cancelRide(String id, String reason, String note) =>
      db.rpc('cancel_ride', params: {'p_ride_id': id, 'p_reason': reason, 'p_note': note});
}

// =====================================================================
// الإدارة
// =====================================================================
class AdminApi {
  /// طلبات الخدمات لكل الخدمات (الإدارة ترى الكل بحكم RLS)، مع فلتر اختياري
  Future<List<ServiceRequest>> serviceRequests({String? serviceId, String? status}) async {
    var q = db.from('service_requests').select();
    if (serviceId != null) q = q.eq('service_id', serviceId);
    if (status != null) q = q.eq('status', status);
    final r = await q.order('created_at', ascending: false).limit(200);
    return r.map(ServiceRequest.fromJson).toList();
  }

  /// مجموع العمولات حسب الخدمة (الصفوف المكتملة فقط)
  Future<Map<String, int>> serviceCommissionTotals() async {
    final r = await db.from('service_commissions').select('service_id, amount');
    final out = <String, int>{};
    for (final m in r) {
      final id = m['service_id'] as String;
      out[id] = (out[id] ?? 0) + ((m['amount'] as num?)?.toInt() ?? 0);
    }
    return out;
  }

  const AdminApi();

  Future<Map<String, dynamic>> stats() async => (await db.rpc('admin_stats')) as Json;

  /// تقارير الرسوم البيانية (يحتاج migration 0006)
  /// تشغيل/إيقاف خدمة وتعديل اسمها ووصفها (الإدارة فقط)
  Future<void> setServiceActive(String id, bool active, {String? name, String? description}) =>
      db.rpc('admin_update_service', params: {'p_id': id, 'p_is_active': active, 'p_name_ar': name, 'p_description': description});

  /// إعداد العمولة لخدمة: free · percent (حتى 50%) · fixed
  Future<void> setServiceCommission(String id, String model, double value) =>
      db.rpc('admin_set_service_commission', params: {'p_service_id': id, 'p_model': model, 'p_value': value});

  Future<Map<String, dynamic>> serviceCommissions() async {
    final r = await db.from('app_settings').select('value').eq('key', 'service_commissions').maybeSingle();
    return (r?['value'] as Map?)?.cast<String, dynamic>() ?? {};
  }

  /// نقاط الاستدلال حسب الحالة (الإدارة ترى الكل بحكم RLS)
  Future<List<MapPlace>> mapPlaces(String status) async {
    final r = await db.from('map_places').select().eq('status', status).order('updated_at', ascending: false).limit(300);
    return r.map(MapPlace.fromJson).toList();
  }

  /// إضافة أو تعديل نقطة. التعديل يعيدها لمسودة حتى تُراجع من جديد.
  Future<MapPlace> saveMapPlace({String? id, required String name, required String kind, required double lat, required double lng, String description = ''}) async =>
      MapPlace.fromJson((await db.rpc('admin_save_map_place', params: {
        'p_id': id,
        'p_name': name,
        'p_kind': kind,
        'p_lat': lat,
        'p_lng': lng,
        'p_description': description,
      })) as Json);

  /// اعتماد أو رفض نقطة. الرفض يحتاج سبباً.
  Future<MapPlace> reviewMapPlace(String id, {required bool approve, String reason = ''}) async =>
      MapPlace.fromJson((await db.rpc('admin_review_map_place', params: {
        'p_id': id,
        'p_status': approve ? 'approved' : 'rejected',
        'p_reason': reason,
      })) as Json);

  /// حذف مسودة أو نقطة مرفوضة فقط (المعتمدة لا تنحذف)
  Future<void> deleteMapPlace(String id) => db.rpc('admin_delete_map_place', params: {'p_id': id});

  /// حسابات الكباتن مع المستحق عليهم (migration 0009)
  Future<List<DriverAccountRow>> driverAccounts() async =>
      [for (final e in (await db.rpc('admin_driver_accounts')) as List) DriverAccountRow.fromJson(e as Json)];

  Future<CaptainStatement> driverAccount(String driverId, {DateTime? from, DateTime? to}) async => CaptainStatement.fromJson(
        (await db.rpc('admin_driver_account', params: {
          'p_driver_id': driverId,
          'p_from': from?.toUtc().toIso8601String(),
          'p_to': to?.toUtc().toIso8601String(),
        })) as Json,
      );

  /// تسجيل تسديد نقدي استلمته الإدارة فعلاً. لا يتجاوز المستحق. نفس requestId لا يتكرر.
  Future<void> addDriverPayment(String driverId, int amount, {String note = '', String? requestId}) => db.rpc('admin_add_driver_payment', params: {
        'p_driver_id': driverId,
        'p_amount': amount,
        'p_note': note,
        'p_request_id': requestId ?? _uuid.v4(),
      });

  /// تصحيح بسبب مكتوب، كصف مستقل. موجب يزيد المستحق، سالب ينقصه.
  Future<void> addDriverAdjustment(String driverId, int delta, String reason, {String? requestId}) => db.rpc('admin_add_driver_adjustment', params: {
        'p_driver_id': driverId,
        'p_delta': delta,
        'p_reason': reason,
        'p_request_id': requestId ?? _uuid.v4(),
      });

  /// محافظ المندوبين: النقد اللي بذمتهم للشركة (migration 0023)
  Future<List<DriverWalletRow>> driverWallets() async =>
      [for (final e in (await db.rpc('admin_driver_wallets')) as List) DriverWalletRow.fromJson(e as Json)];

  Future<DriverWallet> driverWallet(String driverId) async =>
      DriverWallet.fromJson((await db.rpc('admin_driver_wallet', params: {'p_driver_id': driverId})) as Json);

  /// تصفير المحفظة بعد استلام المبلغ كاملاً. [amount] لازم يساوي الرصيد بالضبط.
  Future<void> settleDriverWallet(String driverId, int amount, {String note = '', String? requestId}) => db.rpc('admin_settle_driver_wallet', params: {
        'p_driver_id': driverId,
        'p_amount': amount,
        'p_note': note,
        'p_request_id': requestId ?? _uuid.v4(),
      });

  Future<Map<String, dynamic>> driverWalletSetting() async {
    final r = await db.from('app_settings').select('value').eq('key', 'driver_wallet').maybeSingle();
    return (r?['value'] as Map?)?.cast<String, dynamic>() ?? {'enabled': true, 'limit': 200000};
  }

  Future<void> setDriverWallet({required bool enabled, required int limit}) =>
      db.rpc('admin_set_driver_wallet', params: {'p_enabled': enabled, 'p_limit': limit});

  /// نسبة عمولة الكباتن (تنطبق على الإكمالات الجديدة فقط)
  Future<Map<String, dynamic>> driverCommissionSetting() async {
    final r = await db.from('app_settings').select('value').eq('key', 'driver_commission').maybeSingle();
    return (r?['value'] as Map?)?.cast<String, dynamic>() ?? {'enabled': false, 'percent': 10};
  }

  Future<void> setDriverCommission({required bool enabled, required double percent}) =>
      db.rpc('admin_set_driver_commission', params: {'p_enabled': enabled, 'p_percent': percent});

  Future<Map<String, dynamic>> reports({int days = 14}) async => (await db.rpc('admin_reports', params: {'p_days': days})) as Json;

  /// بيانات خريطة العمليات: سائقين بآخر موقع، طلبات جارية، محلات معتمدة، مناطق
  /// بيانات خريطة العمليات. [busyDriverIds] = السائقون اللي عندهم رحلة أو مهمة جارية الآن.
  Future<({List<Driver> drivers, List<Order> activeOrders, List<Merchant> merchants, List<ServiceArea> areas, Set<String> busyDriverIds})> opsMap() async {
    final r = await Future.wait([
      db.from('drivers').select('*, vehicles(*), users(full_name, phone)').not('last_lat', 'is', null),
      db.from('orders').select('*, merchants(name, logo_url, lat, lng)').not('status', 'in', '(delivered,cancelled)').limit(200),
      db.from('merchants').select().eq('status', 'approved'),
      db.from('service_areas').select(),
      db.from('rides').select('driver_id').not('driver_id', 'is', null).inFilter('status', ['accepted', 'arrived', 'in_progress']),
      db.from('delivery_tasks').select('driver_id').not('driver_id', 'is', null).inFilter('status', ['assigned', 'picked_up', 'on_the_way']),
    ]);
    final busy = <String>{
      for (final row in [...(r[4] as List), ...(r[5] as List)]) (row as Map)['driver_id'] as String,
    };
    return (
      drivers: (r[0] as List).map((e) => Driver.fromJson(e as Json)).toList(),
      activeOrders: (r[1] as List).map((e) => Order.fromJson(e as Json)).toList(),
      merchants: (r[2] as List).map((e) => Merchant.fromJson(e as Json)).toList(),
      areas: (r[3] as List).map((e) => ServiceArea.fromJson(e as Json)).toList(),
      busyDriverIds: busy,
    );
  }

  /// مواقع السائقين مباشرة (Realtime). الإدارة فقط تقرأ جدول drivers بحكم RLS.
  /// الصف لا يحمل أسماء المستخدمين، فالشاشة تدمج الاسم من التحميل الكامل.
  Stream<List<Driver>> watchDriverLocations() => db
      .from('drivers')
      .stream(primaryKey: ['id'])
      .map((rows) => rows.map(Driver.fromJson).toList());

  // ---------- المحلات ----------
  Future<List<Merchant>> merchants({String? status, String? categoryId, String? search}) async {
    var q = db.from('merchants').select();
    if (status != null) q = q.eq('status', status);
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (search != null && search.trim().isNotEmpty) q = q.ilike('name', '%${search.trim()}%');
    final r = await q.order('created_at', ascending: false);
    return r.map(Merchant.fromJson).toList();
  }

  Future<Merchant> saveMerchant(String? id, Json data) async {
    final r = id == null
        ? await db.from('merchants').insert(data).select().single()
        : await db.from('merchants').update(data).eq('id', id).select().single();
    return Merchant.fromJson(r);
  }

  /// يحذف المحل فقط إذا ما عنده طلبات/حجوزات؛ غير ذلك يرمي merchant_has_history (والحل: إيقاف).
  Future<void> deleteMerchant(String id) => db.rpc('admin_delete_merchant', params: {'p_merchant_id': id});

  // ---------- العمولة ----------
  Future<Map<String, dynamic>> commissionSummary({int days = 30}) async =>
      (await db.rpc('admin_commission_summary', params: {'p_days': days})) as Json;

  Future<void> addSettlement(String merchantId, int amount, {String note = ''}) =>
      db.rpc('admin_add_settlement', params: {'p_merchant_id': merchantId, 'p_amount': amount, 'p_note': note});

  Future<void> linkOwner(String merchantId, String? userId) =>
      db.rpc('admin_link_merchant_owner', params: {'p_merchant_id': merchantId, 'p_user_id': userId});

  Future<Set<String>> merchantServiceIds(String merchantId) async {
    final r = await db.from('merchant_services').select('service_id').eq('merchant_id', merchantId);
    return r.map((e) => e['service_id'] as String).toSet();
  }

  Future<void> setMerchantServices(String merchantId, Set<String> serviceIds) async {
    await db.from('merchant_services').delete().eq('merchant_id', merchantId);
    if (serviceIds.isNotEmpty) {
      await db.from('merchant_services').insert(serviceIds.map((s) => {'merchant_id': merchantId, 'service_id': s}).toList());
    }
  }

  // ---------- المستخدمون ----------
  Future<List<(AppUser, Set<AppRole>)>> users({String? search, int limit = 100}) async {
    var q = db.from('users').select('*, user_roles(role)');
    if (search != null && search.trim().isNotEmpty) {
      final s = search.trim();
      q = q.or('full_name.ilike.%$s%,phone.ilike.%$s%');
    }
    final r = await q.order('created_at', ascending: false).limit(limit);
    return r
        .map((j) => (
              AppUser.fromJson(j),
              ((j['user_roles'] as List?) ?? const []).map((e) => AppRole.values.byName(e['role'] as String)).toSet(),
            ))
        .toList();
  }

  Future<AppUser?> userByPhone(String phone07) async {
    final r = await db.from('users').select().eq('phone', phone07).maybeSingle();
    return r == null ? null : AppUser.fromJson(r);
  }

  Future<void> setUserActive(String userId, bool active) => db.from('users').update({'is_active': active}).eq('id', userId);

  Future<void> setRole(String userId, AppRole role, bool grant) =>
      db.rpc('admin_set_role', params: {'p_user_id': userId, 'p_role': role.name, 'p_grant': grant});

  // ---------- السائقون ----------
  Future<List<Driver>> drivers() async {
    final r = await db.from('drivers').select('*, vehicles(*), users(full_name, phone)').order('created_at', ascending: false);
    return r.map(Driver.fromJson).toList();
  }

  Future<void> upsertDriver({required String userId, required VehicleType vehicle, String? areaId, required String plate, required String model, required String color, required bool active}) =>
      db.rpc('admin_upsert_driver', params: {
        'p_user_id': userId,
        'p_vehicle': vehicle.name,
        'p_area_id': areaId,
        'p_plate': plate,
        'p_model': model,
        'p_color': color,
        'p_active': active,
      });

  // ---------- الطلبات بكل أنواعها ----------
  Stream<List<Order>> watchOrders() => db
      .from('orders')
      .stream(primaryKey: ['id'])
      .order('created_at')
      .limit(300)
      .map((rows) => rows.map(Order.fromJson).toList());

  Future<List<Order>> orders({String? status, List<String>? statuses, String? categoryId, String? customerId, int limit = 200}) async {
    var q = db.from('orders').select('*, order_items(*), merchants!inner(name, logo_url, lat, lng, category_id)');
    if (status != null) q = q.eq('status', status);
    if (statuses != null) q = q.inFilter('status', statuses);
    if (customerId != null) q = q.eq('customer_id', customerId);
    if (categoryId != null) q = q.eq('merchants.category_id', categoryId);
    final r = await q.order('created_at', ascending: false).limit(limit);
    return r.map(Order.fromJson).toList();
  }

  Future<List<Ride>> rides({String? vehicle, String? status, List<String>? statuses}) async {
    var q = db.from('rides').select();
    if (vehicle != null) q = q.eq('vehicle', vehicle);
    if (status != null) q = q.eq('status', status);
    if (statuses != null) q = q.inFilter('status', statuses);
    final r = await q.order('created_at', ascending: false).limit(200);
    return r.map(Ride.fromJson).toList();
  }

  Future<List<DeliveryTask>> errands({String? status, List<String>? statuses}) async {
    var q = db.from('delivery_tasks').select().neq('kind', 'order');
    if (status != null) q = q.eq('status', status);
    if (statuses != null) q = q.inFilter('status', statuses);
    final r = await q.order('created_at', ascending: false).limit(200);
    return r.map(DeliveryTask.fromJson).toList();
  }

  Future<List<ServiceBooking>> bookings({String? status, List<String>? statuses}) async {
    var q = db.from('service_bookings').select(CustomerApi.bookingSelect);
    if (status != null) q = q.eq('status', status);
    if (statuses != null) q = q.inFilter('status', statuses);
    final r = await q.order('created_at', ascending: false).limit(200);
    return r.map(ServiceBooking.fromJson).toList();
  }

  Future<void> cancelOrder(String id, String reason) => db.rpc('admin_cancel_order', params: {'p_order_id': id, 'p_reason': reason});

  // ---------- الإلغاءات والإيقافات ----------
  /// ملخص اليوم (بتوقيت بغداد) وأسباب الإلغاء
  Future<Json> cancellationSummary() async => Map<String, dynamic>.from(await db.rpc('admin_cancellation_summary') as Json);

  /// سجل الإلغاءات مع فلتر الطرف والبحث (رقم الرحلة، اسم أو هاتف الزبون أو السائق)
  Future<List<Json>> cancellations({String? party, String? search}) async {
    final r = await db.rpc('admin_list_cancellations', params: {'p_party': party, 'p_search': search, 'p_limit': 150}) as List;
    return r.cast<Json>();
  }

  Future<List<Json>> restrictions({bool activeOnly = true}) async {
    final r = await db.rpc('admin_list_restrictions', params: {'p_active_only': activeOnly, 'p_limit': 150}) as List;
    return r.cast<Json>();
  }

  Future<void> liftRestriction(String id, String reason) => db.rpc('admin_lift_restriction', params: {'p_restriction_id': id, 'p_reason': reason});

  Future<List<Json>> auditLog() async {
    final r = await db.rpc('admin_audit_list', params: {'p_limit': 150}) as List;
    return r.cast<Json>();
  }

  // ---------- المناطق ----------
  Future<void> saveArea(String? id, Json data) async {
    if (id == null) {
      await db.from('service_areas').insert(data);
    } else {
      await db.from('service_areas').update(data).eq('id', id);
    }
  }

  Future<void> deleteArea(String id) => db.from('service_areas').delete().eq('id', id);

  // ---------- العروض ----------
  Future<List<Promotion>> promotions() async {
    final r = await db.from('promotions').select().order('created_at', ascending: false);
    return r.map(Promotion.fromJson).toList();
  }

  Future<void> savePromotion(String? id, Json data) async {
    if (id == null) {
      await db.from('promotions').insert(data);
    } else {
      await db.from('promotions').update(data).eq('id', id);
    }
  }

  Future<void> deletePromotion(String id) => db.from('promotions').delete().eq('id', id);

  // ---------- الخدمات المنزلية والأقسام ----------
  Future<List<HomeService>> allHomeServices() async {
    final r = await db.from('home_services').select().order('sort', ascending: true);
    return r.map(HomeService.fromJson).toList();
  }

  Future<void> saveHomeService(String? id, String name, bool active) async {
    if (id == null) {
      final next = (await db.from('home_services').select('sort').order('sort', ascending: false).limit(1));
      final sort = next.isEmpty ? 1 : ((next.first['sort'] as num).toInt() + 1);
      await db.from('home_services').insert({'name': name.trim(), 'is_active': active, 'sort': sort});
    } else {
      await db.from('home_services').update({'name': name.trim(), 'is_active': active}).eq('id', id);
    }
  }

  Future<List<MerchantCategory>> allCategories() async {
    final r = await db.from('merchant_categories').select().order('sort', ascending: true);
    return r.map(MerchantCategory.fromJson).toList();
  }

  Future<List<BusinessActivity>> allBusinessActivities() async {
    final r = await db.from('business_activities').select().order('sort', ascending: true);
    return r.map(BusinessActivity.fromJson).toList();
  }

  Future<void> saveBusinessActivity({required String key, required String label, required String groupName, required bool isActive}) =>
      db.from('business_activities').upsert({'key': key, 'label': label.trim(), 'group_name': groupName, 'is_active': isActive});

  Future<void> setBusinessActivityActive(String key, bool active) => db.from('business_activities').update({'is_active': active}).eq('key', key);

  /// قسم جديد للمحلات (kind = store). المعرّف يُولَّد من الوقت لأن الأدمن يكتب الاسم فقط.
  Future<void> addStoreCategory(String name) => db.from('merchant_categories').insert({
        'id': 'cat_${DateTime.now().millisecondsSinceEpoch}',
        'name': name.trim(),
        'kind': 'store',
        'icon': 'store',
        'sort': 50,
        'is_active': true,
      });

  Future<void> setCategoryActive(String id, bool active) => db.from('merchant_categories').update({'is_active': active}).eq('id', id);

  // ---------- الإعدادات ----------
  Future<void> saveSetting(String key, Object value) =>
      db.from('app_settings').upsert({'key': key, 'value': value, 'updated_at': DateTime.now().toUtc().toIso8601String()});
}

// =====================================================================
// رفع الصور
// =====================================================================
class MediaApi {
  const MediaApi();

  /// يرفع صورة ويرجّع رابطها العام. [folder] مثل: `merchants/ID` أو `bookings/UID`
  Future<String> upload(String folder, Uint8List bytes, {String ext = 'jpg'}) async {
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}_${_uuid.v4().substring(0, 8)}.$ext';
    await db.storage.from('media').uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: true, cacheControl: '31536000'),
        );
    return db.storage.from('media').getPublicUrl(path);
  }

  /// يرفع فيديو ويرجّع مساره داخل الحاوية (مو الرابط). [folder] مثل `merchants/ID/videos`
  Future<String> uploadVideo(String folder, Uint8List bytes, {String ext = 'mp4'}) async {
    final e = ext.toLowerCase();
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}_${_uuid.v4().substring(0, 8)}.$e';
    final type = switch (e) { 'mov' => 'video/quicktime', 'webm' => 'video/webm', '3gp' => 'video/3gpp', _ => 'video/mp4' };
    await db.storage.from('media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type, upsert: false, cacheControl: '31536000'));
    return path;
  }

  /// الرابط العام لملف بالحاوية
  String publicUrl(String path) => db.storage.from('media').getPublicUrl(path);

  /// يمسح ملف (الأخطاء تنهمل: الملف ممكن ما موجود)
  Future<void> remove(String path) async {
    try {
      await db.storage.from('media').remove([path]);
    } catch (_) {}
  }
}

const catalogApi = CatalogApi();
const customerApi = CustomerApi();
const merchantApi = MerchantApi();
const driverApi = DriverApi();
const adminApi = AdminApi();
const mediaApi = MediaApi();
