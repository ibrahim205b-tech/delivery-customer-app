// نماذج البيانات المطابقة لجداول Supabase (supabase/migrations/0001_schema.sql).

typedef Json = Map<String, dynamic>;

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();
double? _dn(dynamic v) => v == null ? null : (v as num).toDouble();
int _i(dynamic v) => v == null ? 0 : (v as num).toInt();
DateTime _t(dynamic v) => DateTime.parse(v as String).toLocal();
DateTime? _tn(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();
String _s(dynamic v) => (v ?? '') as String;

enum AppRole { customer, merchant, driver, admin }

class AppUser {
  final String id;
  final String fullName;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;

  const AppUser({required this.id, required this.fullName, this.phone, required this.isActive, required this.createdAt});

  factory AppUser.fromJson(Json j) => AppUser(
        id: j['id'] as String,
        fullName: _s(j['full_name']),
        phone: j['phone'] as String?,
        isActive: j['is_active'] as bool? ?? true,
        createdAt: _t(j['created_at']),
      );
}

enum CategoryKind { store, homeService, ride, courier, parcel }

CategoryKind _kind(String s) => switch (s) {
      'home_service' => CategoryKind.homeService,
      'ride' => CategoryKind.ride,
      'courier' => CategoryKind.courier,
      'parcel' => CategoryKind.parcel,
      _ => CategoryKind.store,
    };

class MerchantCategory {
  final String id;
  final String name;
  final CategoryKind kind;
  final String icon;
  final int sort;
  final bool isActive;

  const MerchantCategory({required this.id, required this.name, required this.kind, required this.icon, required this.sort, required this.isActive});

  factory MerchantCategory.fromJson(Json j) => MerchantCategory(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: _kind(j['kind'] as String),
        icon: j['icon'] as String,
        sort: _i(j['sort']),
        isActive: j['is_active'] as bool? ?? true,
      );
}

class ServiceArea {
  final String id;
  final String name;
  final String city;
  final double centerLat;
  final double centerLng;
  final double radiusKm;
  final bool isActive;

  const ServiceArea({required this.id, required this.name, required this.city, required this.centerLat, required this.centerLng, required this.radiusKm, required this.isActive});

  factory ServiceArea.fromJson(Json j) => ServiceArea(
        id: j['id'] as String,
        name: j['name'] as String,
        city: j['city'] as String,
        centerLat: _d(j['center_lat']),
        centerLng: _d(j['center_lng']),
        radiusKm: _d(j['radius_km']),
        isActive: j['is_active'] as bool? ?? true,
      );

  Json toJson() => {
        'name': name,
        'city': city,
        'center_lat': centerLat,
        'center_lng': centerLng,
        'radius_km': radiusKm,
        'is_active': isActive,
      };
}

enum MerchantStatus { pending, approved, suspended }

class DayHours {
  final String open;
  final String close;
  final bool closed;
  const DayHours({this.open = '09:00', this.close = '23:00', this.closed = false});

  factory DayHours.fromJson(Json? j) =>
      j == null ? const DayHours() : DayHours(open: _s(j['open']).isEmpty ? '09:00' : j['open'], close: _s(j['close']).isEmpty ? '23:00' : j['close'], closed: j['closed'] == true);
  Json toJson() => {'open': open, 'close': close, 'closed': closed};
  DayHours copyWith({String? open, String? close, bool? closed}) =>
      DayHours(open: open ?? this.open, close: close ?? this.close, closed: closed ?? this.closed);
}

class Merchant {
  final String id;
  final String? ownerId;
  final String categoryId;
  final String? areaId;
  final String name;
  final String description;
  final String addressText;
  final double lat;
  final double lng;
  final String phone;
  final String? coverUrl;
  final String? logoUrl;
  final int deliveryFee;
  final int minOrder;
  final int prepMinutes;
  final double deliveryRadiusKm;
  final Map<String, DayHours> workingHours; // "0".."6" (0 = الأحد)
  final MerchantStatus status;
  /// نوع النشاط (store, pitch_owner, provider...). القيمة الافتراضية متجر.
  final String businessType;
  /// هل اختار صاحب الحساب نشاطه بنفسه؟ إذا لا، يظهر له اختيار النشاط عند الدخول.
  final bool activityChosen;
  final bool isAcceptingOrders;
  final double ratingAvg;
  final int ratingCount;
  final int orderCount;
  final DateTime createdAt;

  /// نسبة عمولة خاصة بالمحل (null = النسبة العامة). تظهر للإدارة والتاجر فقط.
  final double? commissionPercent;

  const Merchant({
    required this.id,
    this.ownerId,
    required this.categoryId,
    this.areaId,
    required this.name,
    required this.description,
    required this.addressText,
    required this.lat,
    required this.lng,
    required this.phone,
    this.coverUrl,
    this.logoUrl,
    required this.deliveryFee,
    required this.minOrder,
    required this.prepMinutes,
    required this.deliveryRadiusKm,
    required this.workingHours,
    required this.status,
    this.businessType = 'store',
    this.activityChosen = true,
    required this.isAcceptingOrders,
    required this.ratingAvg,
    required this.ratingCount,
    required this.orderCount,
    required this.createdAt,
    this.commissionPercent,
  });

  factory Merchant.fromJson(Json j) {
    final wh = <String, DayHours>{};
    final raw = j['working_hours'];
    if (raw is Map) {
      raw.forEach((k, v) => wh['$k'] = DayHours.fromJson((v as Map).cast<String, dynamic>()));
    }
    return Merchant(
      id: j['id'] as String,
      ownerId: j['owner_id'] as String?,
      categoryId: j['category_id'] as String,
      areaId: j['area_id'] as String?,
      name: j['name'] as String,
      description: _s(j['description']),
      addressText: _s(j['address_text']),
      lat: _d(j['lat']),
      lng: _d(j['lng']),
      phone: _s(j['phone']),
      coverUrl: j['cover_url'] as String?,
      logoUrl: j['logo_url'] as String?,
      deliveryFee: _i(j['delivery_fee']),
      minOrder: _i(j['min_order']),
      prepMinutes: _i(j['prep_minutes']),
      deliveryRadiusKm: _d(j['delivery_radius_km']),
      workingHours: wh,
      status: MerchantStatus.values.byName(j['status'] as String),
      businessType: (j['business_type'] as String?) ?? 'store',
      activityChosen: j['activity_chosen'] as bool? ?? true,
      isAcceptingOrders: j['is_accepting_orders'] as bool? ?? true,
      ratingAvg: _d(j['rating_avg']),
      ratingCount: _i(j['rating_count']),
      orderCount: _i(j['order_count']),
      commissionPercent: (j['commission_percent'] as num?)?.toDouble(),
      createdAt: _t(j['created_at']),
    );
  }

  /// نفس منطق merchant_is_open بالخادم (للعرض فقط؛ الخادم هو الحكم النهائي).
  bool get isOpenNow {
    if (status != MerchantStatus.approved || !isAcceptingOrders) return false;
    final now = DateTime.now().toUtc().add(const Duration(hours: 3)); // توقيت بغداد
    final day = workingHours['${now.weekday % 7}'];
    if (day == null) return true;
    if (day.closed) return false;
    int mins(String hhmm) {
      final p = hhmm.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    final t = now.hour * 60 + now.minute;
    final o = mins(day.open), c = mins(day.close);
    if (c > o) return t >= o && t < c;
    return t >= o || t < c;
  }

  int etaMinutes(double distanceKm) => prepMinutes + (distanceKm * 4).ceil().clamp(5, 120);
}

class ProductCategory {
  final String id;
  final String merchantId;
  final String name;
  final int sort;
  const ProductCategory({required this.id, required this.merchantId, required this.name, required this.sort});
  factory ProductCategory.fromJson(Json j) =>
      ProductCategory(id: j['id'] as String, merchantId: j['merchant_id'] as String, name: j['name'] as String, sort: _i(j['sort']));
}

class Product {
  final String id;
  final String merchantId;
  final String? categoryId;
  final String name;
  final String description;
  final int price;
  final bool isAvailable;
  final int? stock;
  final int sort;
  final List<String> images;
  /// السعر قبل الخصم (اختياري). العرض حقيقي فقط إذا كان أكبر من السعر الحالي.
  final int? compareAtPrice;

  bool get isOnOffer => compareAtPrice != null && compareAtPrice! > price;
  int get discountPercent => isOnOffer ? ((compareAtPrice! - price) * 100 / compareAtPrice!).round() : 0;

  const Product({
    required this.id,
    required this.merchantId,
    this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    required this.isAvailable,
    this.stock,
    required this.sort,
    this.images = const [],
    this.compareAtPrice,
  });

  factory Product.fromJson(Json j) {
    final imgs = (j['product_images'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final sorted = [...imgs]..sort((a, b) => _i(a['sort']).compareTo(_i(b['sort'])));
    return Product(
      id: j['id'] as String,
      merchantId: j['merchant_id'] as String,
      categoryId: j['category_id'] as String?,
      name: j['name'] as String,
      description: _s(j['description']),
      price: _i(j['price']),
      isAvailable: j['is_available'] as bool? ?? true,
      stock: j['stock'] == null ? null : _i(j['stock']),
      sort: _i(j['sort']),
      images: sorted.map((e) => e['url'] as String).toList(),
      compareAtPrice: j['compare_at_price'] == null ? null : _i(j['compare_at_price']),
    );
  }

  String? get imageUrl => images.isEmpty ? null : images.first;
}

/// فيديو قصير ينشره صاحب المطعم. الملف بحاوية media، والمسار بـ [videoPath].
class MerchantVideo {
  final String id;
  final String merchantId;
  final String videoPath;
  final String caption;
  final String? productId;
  final int? durationSec;
  final bool isHidden;
  final int viewCount;
  final DateTime createdAt;
  /// المحل (يجي ويا فيديوهات الزبون)
  final Merchant? merchant;

  const MerchantVideo({
    required this.id,
    required this.merchantId,
    required this.videoPath,
    required this.caption,
    this.productId,
    this.durationSec,
    required this.isHidden,
    required this.viewCount,
    required this.createdAt,
    this.merchant,
  });

  factory MerchantVideo.fromJson(Json j) => MerchantVideo(
        id: j['id'] as String,
        merchantId: j['merchant_id'] as String,
        videoPath: j['video_path'] as String,
        caption: _s(j['caption']),
        productId: j['product_id'] as String?,
        durationSec: j['duration_sec'] == null ? null : _i(j['duration_sec']),
        isHidden: j['is_hidden'] as bool? ?? false,
        viewCount: _i(j['view_count']),
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        merchant: j['merchants'] is Map ? Merchant.fromJson((j['merchants'] as Map).cast<String, dynamic>()) : null,
      );
}

class Address {
  final String id;
  final String userId;
  final String label;
  final String details;
  final String landmark;
  final double lat;
  final double lng;
  final bool isDefault;

  const Address({required this.id, required this.userId, required this.label, required this.details, required this.landmark, required this.lat, required this.lng, required this.isDefault});

  factory Address.fromJson(Json j) => Address(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        label: _s(j['label']),
        details: _s(j['details']),
        landmark: _s(j['landmark']),
        lat: _d(j['lat']),
        lng: _d(j['lng']),
        isDefault: j['is_default'] as bool? ?? false,
      );

  String get oneLine => [label, details].where((e) => e.isNotEmpty).join(' · ');
}

enum OrderStatus { placed, accepted, preparing, ready, pickedUp, onTheWay, delivered, cancelled }

OrderStatus orderStatusFrom(String s) => switch (s) {
      'picked_up' => OrderStatus.pickedUp,
      'on_the_way' => OrderStatus.onTheWay,
      _ => OrderStatus.values.byName(s),
    };

String orderStatusDb(OrderStatus s) => switch (s) {
      OrderStatus.pickedUp => 'picked_up',
      OrderStatus.onTheWay => 'on_the_way',
      _ => s.name,
    };

extension OrderStatusX on OrderStatus {
  String get label => switch (this) {
        OrderStatus.placed => 'تم إرسال الطلب',
        OrderStatus.accepted => 'المحل وافق على الطلب',
        OrderStatus.preparing => 'قيد التحضير',
        OrderStatus.ready => 'جاهز للاستلام',
        OrderStatus.pickedUp => 'المندوب استلم الطلب',
        OrderStatus.onTheWay => 'في الطريق',
        OrderStatus.delivered => 'تم التسليم',
        OrderStatus.cancelled => 'ملغي',
      };
  bool get isActive => this != OrderStatus.delivered && this != OrderStatus.cancelled;

  /// ترتيب المراحل المعروضة (الملغي خارجها)
  int get stepIndex => this == OrderStatus.cancelled ? -1 : index;
}

class OrderItem {
  final String id;
  final String? productId;
  final String name;
  final int unitPrice;
  final int qty;
  final String note;
  const OrderItem({required this.id, this.productId, required this.name, required this.unitPrice, required this.qty, required this.note});
  factory OrderItem.fromJson(Json j) => OrderItem(
        id: j['id'] as String,
        productId: j['product_id'] as String?,
        name: j['name'] as String,
        unitPrice: _i(j['unit_price']),
        qty: _i(j['qty']),
        note: _s(j['note']),
      );
}

class Order {
  final String id;
  final String code;
  final String customerId;
  final String merchantId;
  final String? driverId;
  final OrderStatus status;
  final String customerName;
  final String customerPhone;
  final String addressText;
  final double addressLat;
  final double addressLng;
  final String? driverName;
  final String? driverPhone;
  final String? driverVehicle;
  final double? driverLat;
  final double? driverLng;
  /// وقت آخر موقع أرسله السائق لهذا الطلب/الرحلة/المهمة (null قبل أول تحديث)
  final DateTime? driverLocatedAt;
  final int subtotal;
  final int deliveryFee;
  final int total;
  final String customerNote;
  final String? cancelReason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<OrderItem> items;
  final String? merchantName;
  final String? merchantLogo;
  final double? merchantLat;
  final double? merchantLng;

  const Order({
    required this.id,
    required this.code,
    required this.customerId,
    required this.merchantId,
    this.driverId,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    required this.addressText,
    required this.addressLat,
    required this.addressLng,
    this.driverName,
    this.driverPhone,
    this.driverVehicle,
    this.driverLat,
    this.driverLng,
    this.driverLocatedAt,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.customerNote,
    this.cancelReason,
    required this.createdAt,
    required this.updatedAt,
    this.items = const [],
    this.merchantName,
    this.merchantLogo,
    this.merchantLat,
    this.merchantLng,
  });

  factory Order.fromJson(Json j) {
    final m = j['merchants'] as Map<String, dynamic>?;
    return Order(
      id: j['id'] as String,
      code: j['code'] as String,
      customerId: j['customer_id'] as String,
      merchantId: j['merchant_id'] as String,
      driverId: j['driver_id'] as String?,
      status: orderStatusFrom(j['status'] as String),
      customerName: _s(j['customer_name']),
      customerPhone: _s(j['customer_phone']),
      addressText: _s(j['address_text']),
      addressLat: _d(j['address_lat']),
      addressLng: _d(j['address_lng']),
      driverName: j['driver_name'] as String?,
      driverPhone: j['driver_phone'] as String?,
      driverVehicle: j['driver_vehicle'] as String?,
      driverLat: _dn(j['driver_lat']),
      driverLng: _dn(j['driver_lng']),
        driverLocatedAt: _tn(j['driver_located_at']),
      subtotal: _i(j['subtotal']),
      deliveryFee: _i(j['delivery_fee']),
      total: _i(j['total']),
      customerNote: _s(j['customer_note']),
      cancelReason: j['cancel_reason'] as String?,
      createdAt: _t(j['created_at']),
      updatedAt: _t(j['updated_at']),
      items: ((j['order_items'] as List?) ?? const []).map((e) => OrderItem.fromJson(e as Json)).toList(),
      merchantName: m?['name'] as String?,
      merchantLogo: m?['logo_url'] as String?,
      merchantLat: _dn(m?['lat']),
      merchantLng: _dn(m?['lng']),
    );
  }

  /// يدمج تحديث لحظي (صف orders فقط) مع البيانات المرتبطة الموجودة
  Order mergeRow(Json row) {
    final updated = Order.fromJson({
      ...row,
      'order_items': null,
      'merchants': null,
    });
    return Order(
      id: updated.id,
      code: updated.code,
      customerId: updated.customerId,
      merchantId: updated.merchantId,
      driverId: updated.driverId,
      status: updated.status,
      customerName: updated.customerName,
      customerPhone: updated.customerPhone,
      addressText: updated.addressText,
      addressLat: updated.addressLat,
      addressLng: updated.addressLng,
      driverName: updated.driverName,
      driverPhone: updated.driverPhone,
      driverVehicle: updated.driverVehicle,
      driverLat: updated.driverLat,
      driverLng: updated.driverLng,
      driverLocatedAt: updated.driverLocatedAt,
      subtotal: updated.subtotal,
      deliveryFee: updated.deliveryFee,
      total: updated.total,
      customerNote: updated.customerNote,
      cancelReason: updated.cancelReason,
      createdAt: updated.createdAt,
      updatedAt: updated.updatedAt,
      items: items,
      merchantName: merchantName,
      merchantLogo: merchantLogo,
      merchantLat: merchantLat,
      merchantLng: merchantLng,
    );
  }

  String get itemsSummary => items.map((e) => '${e.qty}× ${e.name}').join('، ');
}

class OrderStatusEvent {
  final OrderStatus status;
  final DateTime at;
  final String? note;
  const OrderStatusEvent(this.status, this.at, this.note);
  factory OrderStatusEvent.fromJson(Json j) => OrderStatusEvent(orderStatusFrom(j['status'] as String), _t(j['created_at']), j['note'] as String?);
}

enum VehicleType { taxi, tuktuk, courier }

extension VehicleTypeX on VehicleType {
  String get label => switch (this) { VehicleType.taxi => 'تكسي', VehicleType.tuktuk => 'تكتك', VehicleType.courier => 'مندوب توصيل' };
}

class Driver {
  final String id;
  final VehicleType vehicleType;
  final String? areaId;
  final bool isActive;
  final bool isAvailable;
  final double? lastLat;
  final double? lastLng;
  final DateTime? lastSeenAt;
  final String? fullName;
  final String? phone;
  final String? plate;
  final String? model;
  final String? color;

  const Driver({
    required this.id,
    required this.vehicleType,
    this.areaId,
    required this.isActive,
    required this.isAvailable,
    this.lastLat,
    this.lastLng,
    this.lastSeenAt,
    this.fullName,
    this.phone,
    this.plate,
    this.model,
    this.color,
  });

  factory Driver.fromJson(Json j) {
    final u = j['users'] as Map<String, dynamic>?;
    final v = j['vehicles'];
    final vm = v is List ? (v.isEmpty ? null : v.first as Map<String, dynamic>) : v as Map<String, dynamic>?;
    return Driver(
      id: j['id'] as String,
      vehicleType: VehicleType.values.byName(j['vehicle_type'] as String),
      areaId: j['area_id'] as String?,
      isActive: j['is_active'] as bool? ?? true,
      isAvailable: j['is_available'] as bool? ?? false,
      lastLat: _dn(j['last_lat']),
      lastLng: _dn(j['last_lng']),
      lastSeenAt: _tn(j['last_seen_at']),
      fullName: u?['full_name'] as String?,
      phone: u?['phone'] as String?,
      plate: vm?['plate'] as String?,
      model: vm?['model'] as String?,
      color: vm?['color'] as String?,
    );
  }
}

enum TaskKind { order, courier, parcel }

enum TaskStatus { requested, assigned, pickedUp, onTheWay, delivered, cancelled }

TaskStatus taskStatusFrom(String s) => switch (s) {
      'picked_up' => TaskStatus.pickedUp,
      'on_the_way' => TaskStatus.onTheWay,
      _ => TaskStatus.values.byName(s),
    };

String taskStatusDb(TaskStatus s) => switch (s) {
      TaskStatus.pickedUp => 'picked_up',
      TaskStatus.onTheWay => 'on_the_way',
      _ => s.name,
    };

extension TaskStatusX on TaskStatus {
  String get label => switch (this) {
        TaskStatus.requested => 'بانتظار مندوب',
        TaskStatus.assigned => 'المندوب بالطريق للاستلام',
        TaskStatus.pickedUp => 'تم الاستلام',
        TaskStatus.onTheWay => 'في الطريق للتسليم',
        TaskStatus.delivered => 'تم التسليم',
        TaskStatus.cancelled => 'ملغي',
      };
  bool get isActive => this != TaskStatus.delivered && this != TaskStatus.cancelled;
}

extension TaskKindX on TaskKind {
  String get label => switch (this) { TaskKind.order => 'توصيل طلب', TaskKind.courier => 'مندوب', TaskKind.parcel => 'توصيل غرض' };
}

class DeliveryTask {
  final String id;
  final TaskKind kind;
  final String? orderId;
  final String customerId;
  final String? driverId;
  final TaskStatus status;
  final String pickupText;
  final double pickupLat;
  final double pickupLng;
  final String dropoffText;
  final double dropoffLat;
  final double dropoffLng;
  final String itemType;
  final String description;
  final String recipientPhone;
  final String notes;
  final String customerName;
  final String customerPhone;
  final String? driverName;
  final String? driverPhone;
  final double? driverLat;
  final double? driverLng;
  /// وقت آخر موقع أرسله السائق لهذا الطلب/الرحلة/المهمة (null قبل أول تحديث)
  final DateTime? driverLocatedAt;
  final double? distanceKm;
  final int fee;
  final DateTime createdAt;

  const DeliveryTask({
    required this.id,
    required this.kind,
    this.orderId,
    required this.customerId,
    this.driverId,
    required this.status,
    required this.pickupText,
    required this.pickupLat,
    required this.pickupLng,
    required this.dropoffText,
    required this.dropoffLat,
    required this.dropoffLng,
    required this.itemType,
    required this.description,
    required this.recipientPhone,
    required this.notes,
    required this.customerName,
    required this.customerPhone,
    this.driverName,
    this.driverPhone,
    this.driverLat,
    this.driverLng,
    this.driverLocatedAt,
    this.distanceKm,
    required this.fee,
    required this.createdAt,
  });

  factory DeliveryTask.fromJson(Json j) => DeliveryTask(
        id: j['id'] as String,
        kind: TaskKind.values.byName(j['kind'] as String),
        orderId: j['order_id'] as String?,
        customerId: j['customer_id'] as String,
        driverId: j['driver_id'] as String?,
        status: taskStatusFrom(j['status'] as String),
        pickupText: _s(j['pickup_text']),
        pickupLat: _d(j['pickup_lat']),
        pickupLng: _d(j['pickup_lng']),
        dropoffText: _s(j['dropoff_text']),
        dropoffLat: _d(j['dropoff_lat']),
        dropoffLng: _d(j['dropoff_lng']),
        itemType: _s(j['item_type']),
        description: _s(j['description']),
        recipientPhone: _s(j['recipient_phone']),
        notes: _s(j['notes']),
        customerName: _s(j['customer_name']),
        customerPhone: _s(j['customer_phone']),
        driverName: j['driver_name'] as String?,
        driverPhone: j['driver_phone'] as String?,
        driverLat: _dn(j['driver_lat']),
        driverLng: _dn(j['driver_lng']),
        driverLocatedAt: _tn(j['driver_located_at']),
        distanceKm: _dn(j['distance_km']),
        fee: _i(j['fee']),
        createdAt: _t(j['created_at']),
      );
}

enum RideStatus { requested, accepted, arrived, inProgress, completed, cancelled }

RideStatus rideStatusFrom(String s) => s == 'in_progress' ? RideStatus.inProgress : RideStatus.values.byName(s);
String rideStatusDb(RideStatus s) => s == RideStatus.inProgress ? 'in_progress' : s.name;

extension RideStatusX on RideStatus {
  String get label => switch (this) {
        RideStatus.requested => 'ندوّر لك على سائق',
        RideStatus.accepted => 'السائق جاي إليك',
        RideStatus.arrived => 'السائق وصل',
        RideStatus.inProgress => 'الرحلة بدأت',
        RideStatus.completed => 'وصلت بالسلامة',
        RideStatus.cancelled => 'ملغية',
      };
  bool get isActive => this != RideStatus.completed && this != RideStatus.cancelled;
}

class Ride {
  final String id;
  final String customerId;
  final String? driverId;
  final VehicleType vehicle;
  final RideStatus status;
  final String pickupText;
  final double pickupLat;
  final double pickupLng;
  final String dropoffText;
  final double dropoffLat;
  final double dropoffLng;
  final double distanceKm;
  final int fare;
  final String customerName;
  final String customerPhone;
  final String? driverName;
  final String? driverPhone;
  final String? driverVehicle;
  final double? driverLat;
  final double? driverLng;
  /// وقت آخر موقع أرسله السائق لهذا الطلب/الرحلة/المهمة (null قبل أول تحديث)
  final DateTime? driverLocatedAt;
  final DateTime createdAt;
  final DateTime? completedAt;

  const Ride({
    required this.id,
    required this.customerId,
    this.driverId,
    required this.vehicle,
    required this.status,
    required this.pickupText,
    required this.pickupLat,
    required this.pickupLng,
    required this.dropoffText,
    required this.dropoffLat,
    required this.dropoffLng,
    required this.distanceKm,
    required this.fare,
    required this.customerName,
    required this.customerPhone,
    this.driverName,
    this.driverPhone,
    this.driverVehicle,
    this.driverLat,
    this.driverLng,
    this.driverLocatedAt,
    required this.createdAt,
    this.completedAt,
  });

  factory Ride.fromJson(Json j) => Ride(
        id: j['id'] as String,
        customerId: j['customer_id'] as String,
        driverId: j['driver_id'] as String?,
        vehicle: VehicleType.values.byName(j['vehicle'] as String),
        status: rideStatusFrom(j['status'] as String),
        pickupText: _s(j['pickup_text']),
        pickupLat: _d(j['pickup_lat']),
        pickupLng: _d(j['pickup_lng']),
        dropoffText: _s(j['dropoff_text']),
        dropoffLat: _d(j['dropoff_lat']),
        dropoffLng: _d(j['dropoff_lng']),
        distanceKm: _d(j['distance_km']),
        fare: _i(j['fare']),
        customerName: _s(j['customer_name']),
        customerPhone: _s(j['customer_phone']),
        driverName: j['driver_name'] as String?,
        driverPhone: j['driver_phone'] as String?,
        driverVehicle: j['driver_vehicle'] as String?,
        driverLat: _dn(j['driver_lat']),
        driverLng: _dn(j['driver_lng']),
        driverLocatedAt: _tn(j['driver_located_at']),
        createdAt: _t(j['created_at']),
        completedAt: _tn(j['completed_at']),
      );
}

class HomeService {
  final String id;
  final String name;
  final String icon;
  final int sort;
  final bool isActive;
  const HomeService({required this.id, required this.name, required this.icon, required this.sort, required this.isActive});
  factory HomeService.fromJson(Json j) =>
      HomeService(id: j['id'] as String, name: j['name'] as String, icon: _s(j['icon']), sort: _i(j['sort']), isActive: j['is_active'] as bool? ?? true);
}

enum BookingStatus { requested, accepted, rejected, inProgress, completed, cancelled }

BookingStatus bookingStatusFrom(String s) => s == 'in_progress' ? BookingStatus.inProgress : BookingStatus.values.byName(s);
String bookingStatusDb(BookingStatus s) => s == BookingStatus.inProgress ? 'in_progress' : s.name;

extension BookingStatusX on BookingStatus {
  String get label => switch (this) {
        BookingStatus.requested => 'بانتظار رد مقدّم الخدمة',
        BookingStatus.accepted => 'مقبول',
        BookingStatus.rejected => 'مرفوض',
        BookingStatus.inProgress => 'قيد التنفيذ',
        BookingStatus.completed => 'مكتمل',
        BookingStatus.cancelled => 'ملغي',
      };
  bool get isActive => this == BookingStatus.requested || this == BookingStatus.accepted || this == BookingStatus.inProgress;
}

class ServiceBooking {
  final String id;
  final String customerId;
  final String serviceId;
  final String providerId;
  final BookingStatus status;
  final String addressText;
  final double lat;
  final double lng;
  final String description;
  final List<String> photoUrls;
  final DateTime preferredTime;
  final String customerName;
  final String customerPhone;
  final String? providerNote;
  final DateTime createdAt;
  final String? serviceName;
  final String? providerName;
  final String? providerPhone;

  const ServiceBooking({
    required this.id,
    required this.customerId,
    required this.serviceId,
    required this.providerId,
    required this.status,
    required this.addressText,
    required this.lat,
    required this.lng,
    required this.description,
    required this.photoUrls,
    required this.preferredTime,
    required this.customerName,
    required this.customerPhone,
    this.providerNote,
    required this.createdAt,
    this.serviceName,
    this.providerName,
    this.providerPhone,
  });

  factory ServiceBooking.fromJson(Json j) => ServiceBooking(
        id: j['id'] as String,
        customerId: j['customer_id'] as String,
        serviceId: j['service_id'] as String,
        providerId: j['provider_id'] as String,
        status: bookingStatusFrom(j['status'] as String),
        addressText: _s(j['address_text']),
        lat: _d(j['lat']),
        lng: _d(j['lng']),
        description: _s(j['description']),
        photoUrls: ((j['photo_urls'] as List?) ?? const []).cast<String>(),
        preferredTime: _t(j['preferred_time']),
        customerName: _s(j['customer_name']),
        customerPhone: _s(j['customer_phone']),
        providerNote: j['provider_note'] as String?,
        createdAt: _t(j['created_at']),
        serviceName: (j['home_services'] as Map?)?['name'] as String?,
        providerName: (j['merchants'] as Map?)?['name'] as String?,
        providerPhone: (j['merchants'] as Map?)?['phone'] as String?,
      );
}

class Promotion {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final String? merchantId;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isActive;

  const Promotion({required this.id, required this.title, required this.description, this.imageUrl, this.merchantId, required this.startsAt, required this.endsAt, required this.isActive});

  factory Promotion.fromJson(Json j) => Promotion(
        id: j['id'] as String,
        title: j['title'] as String,
        description: _s(j['description']),
        imageUrl: j['image_url'] as String?,
        merchantId: j['merchant_id'] as String?,
        startsAt: _t(j['starts_at']),
        endsAt: _t(j['ends_at']),
        isActive: j['is_active'] as bool? ?? true,
      );
}

class AppNotification {
  final int id;
  final String title;
  final String body;
  final Json data;
  final bool isRead;
  final DateTime createdAt;
  const AppNotification({required this.id, required this.title, required this.body, required this.data, required this.isRead, required this.createdAt});
  factory AppNotification.fromJson(Json j) => AppNotification(
        id: _i(j['id']),
        title: j['title'] as String,
        body: _s(j['body']),
        data: (j['data'] as Map?)?.cast<String, dynamic>() ?? const {},
        isRead: j['is_read'] as bool? ?? false,
        createdAt: _t(j['created_at']),
      );
}

// =====================================================================
// دفتر حساب الكابتن (migration 0009) — كل الأرقام من الخادم
// =====================================================================

/// أداء يوم واحد (آخر 7 أيام)
class CaptainDay {
  final DateTime day;
  final int trips;
  final int fares;
  const CaptainDay({required this.day, required this.trips, required this.fares});
  factory CaptainDay.fromJson(Json j) => CaptainDay(day: DateTime.parse(j['day'] as String), trips: _i(j['trips']), fares: _i(j['fares']));
}

/// ملخص مالي وأداء الكابتن
class CaptainSummary {
  final int owed;
  final int commissionTotal, commissionToday, commissionWeek, commissionMonth;
  final int paidTotal, adjustTotal;
  final int faresToday, faresWeek, faresMonth;
  final int tripsDone, tripsDoneToday, tripsCancelled;
  final double? cancelRate;
  final double ratingAvg;
  final List<CaptainDay> last7Days;

  const CaptainSummary({
    required this.owed,
    required this.commissionTotal,
    required this.commissionToday,
    required this.commissionWeek,
    required this.commissionMonth,
    required this.paidTotal,
    required this.adjustTotal,
    required this.faresToday,
    required this.faresWeek,
    required this.faresMonth,
    required this.tripsDone,
    required this.tripsDoneToday,
    required this.tripsCancelled,
    required this.cancelRate,
    required this.ratingAvg,
    required this.last7Days,
  });

  factory CaptainSummary.fromJson(Json j) => CaptainSummary(
        owed: _i(j['owed']),
        commissionTotal: _i(j['commission_total']),
        commissionToday: _i(j['commission_today']),
        commissionWeek: _i(j['commission_week']),
        commissionMonth: _i(j['commission_month']),
        paidTotal: _i(j['paid_total']),
        adjustTotal: _i(j['adjust_total']),
        faresToday: _i(j['fares_today']),
        faresWeek: _i(j['fares_week']),
        faresMonth: _i(j['fares_month']),
        tripsDone: _i(j['trips_done']),
        tripsDoneToday: _i(j['trips_done_today']),
        tripsCancelled: _i(j['trips_cancelled']),
        cancelRate: _dn(j['cancel_rate']),
        ratingAvg: _d(j['rating_avg']),
        last7Days: [for (final e in (j['last_7_days'] as List? ?? const [])) CaptainDay.fromJson(e as Json)],
      );
}

enum LedgerKind { commission, payment, adjustment }

/// حركة مالية واحدة في الدفتر
class LedgerRow {
  final LedgerKind kind;
  final DateTime at;
  /// للعمولة: المبلغ المستحق (موجب). للتسديد: مبلغ المدفوع (يُعرض سالباً من الدالة، نعرضه كما هو). للتصحيح: الفرق على المستحق.
  final int amount;
  final int? fare;
  final double? percent;
  final String ref;
  final String note;
  const LedgerRow({required this.kind, required this.at, required this.amount, this.fare, this.percent, this.ref = '', this.note = ''});

  factory LedgerRow.fromJson(Json j) => LedgerRow(
        kind: switch (j['type'] as String) {
          'payment' => LedgerKind.payment,
          'adjustment' => LedgerKind.adjustment,
          _ => LedgerKind.commission,
        },
        at: _t(j['at']),
        amount: _i(j['amount']),
        fare: j['fare'] == null ? null : _i(j['fare']),
        percent: _dn(j['percent']),
        ref: _s(j['ref']),
        note: _s(j['note']),
      );
}

/// الحساب الكامل: ملخص + سجل حركات
class CaptainStatement {
  final CaptainSummary summary;
  final List<LedgerRow> ledger;
  const CaptainStatement({required this.summary, required this.ledger});
  factory CaptainStatement.fromJson(Json j) => CaptainStatement(
        summary: CaptainSummary.fromJson(j['summary'] as Json),
        ledger: [for (final e in (j['ledger'] as List? ?? const [])) LedgerRow.fromJson(e as Json)],
      );
}

/// صف كابتن في قائمة الإدارة
class DriverAccountRow {
  final String driverId;
  final String name;
  final String phone;
  final VehicleType vehicleType;
  final bool isActive;
  final int owed;
  final int tripsDone;
  const DriverAccountRow({required this.driverId, required this.name, required this.phone, required this.vehicleType, required this.isActive, required this.owed, required this.tripsDone});
  factory DriverAccountRow.fromJson(Json j) => DriverAccountRow(
        driverId: j['driver_id'] as String,
        name: _s(j['name']),
        phone: _s(j['phone']),
        vehicleType: VehicleType.values.byName(j['vehicle_type'] as String),
        isActive: j['is_active'] as bool? ?? true,
        owed: _i(j['owed']),
        tripsDone: _i(j['trips_done']),
      );
}

// =====================================================================
// محفظة المندوب (migration 0023): النقد المحصّل من الطلبات لحد التصفير
// =====================================================================
class WalletOrder {
  final String code;
  final int total;
  final String merchant;
  final DateTime? at;
  const WalletOrder({required this.code, required this.total, required this.merchant, this.at});
  factory WalletOrder.fromJson(Json j) => WalletOrder(
        code: _s(j['code']),
        total: _i(j['total']),
        merchant: _s(j['merchant']),
        at: j['at'] == null ? null : DateTime.tryParse(j['at'] as String)?.toLocal(),
      );
}

class DriverWallet {
  final bool enabled;
  final int limit;
  final int balance;
  final bool locked;
  final DateTime? lastSettledAt;
  final List<WalletOrder> orders;
  const DriverWallet({required this.enabled, required this.limit, required this.balance, required this.locked, this.lastSettledAt, this.orders = const []});

  /// نسبة امتلاء المحفظة من الحد (0..1)
  double get fill => limit <= 0 ? 0 : (balance / limit).clamp(0.0, 1.0);
  int get remaining => (limit - balance).clamp(0, limit);

  factory DriverWallet.fromJson(Json j) => DriverWallet(
        enabled: j['enabled'] as bool? ?? true,
        limit: _i(j['limit']),
        balance: _i(j['balance']),
        locked: j['locked'] as bool? ?? false,
        lastSettledAt: j['last_settled_at'] == null ? null : DateTime.tryParse(j['last_settled_at'] as String)?.toLocal(),
        orders: [for (final o in (j['orders'] as List? ?? const [])) WalletOrder.fromJson(o as Json)],
      );
}

class DriverWalletRow {
  final String driverId;
  final String name;
  final String phone;
  final int balance;
  final int limit;
  final bool locked;
  final int ordersCount;
  final DateTime? lastSettledAt;
  const DriverWalletRow({required this.driverId, required this.name, required this.phone, required this.balance, required this.limit, required this.locked, required this.ordersCount, this.lastSettledAt});
  factory DriverWalletRow.fromJson(Json j) => DriverWalletRow(
        driverId: j['driver_id'] as String,
        name: _s(j['name']),
        phone: _s(j['phone']),
        balance: _i(j['balance']),
        limit: _i(j['limit']),
        locked: j['locked'] as bool? ?? false,
        ordersCount: _i(j['orders_count']),
        lastSettledAt: j['last_settled_at'] == null ? null : DateTime.tryParse(j['last_settled_at'] as String)?.toLocal(),
      );
}

// =====================================================================
// نقاط الاستدلال (migration 0012)
// =====================================================================
const kMapPlaceKinds = <String, String>{
  'landmark': 'معلم',
  'district': 'منطقة سكنية',
  'street': 'شارع أو زقاق',
  'store': 'محل أو متجر',
  'service_point': 'نقطة خدمة',
  'hard_access': 'موقع يصعب الوصول إليه',
  'driver_note': 'ملاحظة سائق عن الطريق',
};

class MapPlace {
  final String id;
  final String name;
  final String kind;
  final String description;
  final double lat;
  final double lng;
  final String? areaId;
  final String status; // draft · approved · rejected
  final String rejectionReason;
  final DateTime? reviewedAt;
  final DateTime updatedAt;

  const MapPlace({
    required this.id,
    required this.name,
    required this.kind,
    required this.description,
    required this.lat,
    required this.lng,
    this.areaId,
    required this.status,
    required this.rejectionReason,
    this.reviewedAt,
    required this.updatedAt,
  });

  String get kindLabel => kMapPlaceKinds[kind] ?? kind;

  factory MapPlace.fromJson(Json j) => MapPlace(
        id: j['id'] as String,
        name: _s(j['name_ar']),
        kind: _s(j['kind']),
        description: _s(j['description']),
        lat: _d(j['lat']),
        lng: _d(j['lng']),
        areaId: j['area_id'] as String?,
        status: _s(j['status']),
        rejectionReason: _s(j['rejection_reason']),
        reviewedAt: _tn(j['reviewed_at']),
        updatedAt: _t(j['updated_at']),
      );
}

// =====================================================================
// WASEL SUPER APP: كتالوج الخدمات (migration 0013)
// =====================================================================
class ServiceGroup {
  final String id;
  final String name;
  final int sortOrder;
  const ServiceGroup({required this.id, required this.name, required this.sortOrder});
  factory ServiceGroup.fromJson(Json j) => ServiceGroup(id: j['id'] as String, name: _s(j['name_ar']), sortOrder: _i(j['sort_order']));
}

class ServiceItem {
  final String id;
  final String groupId;
  final String name;
  final String description;
  final String engine; // none · order · task · ride · booking
  final bool isActive;
  final int sortOrder;
  const ServiceItem({
    required this.id,
    required this.groupId,
    required this.name,
    required this.description,
    required this.engine,
    required this.isActive,
    required this.sortOrder,
  });
  factory ServiceItem.fromJson(Json j) => ServiceItem(
        id: j['id'] as String,
        groupId: j['group_id'] as String,
        name: _s(j['name_ar']),
        description: _s(j['description']),
        engine: _s(j['engine']),
        isActive: j['is_active'] as bool? ?? false,
        sortOrder: _i(j['sort_order']),
      );
}

/// نتيجة البحث الموحد: خدمات مفعّلة + محلات/مقدمو خدمات معتمدون
class SearchResult {
  final List<Json> services;
  final List<Json> merchants;
  const SearchResult({required this.services, required this.merchants});
  factory SearchResult.fromJson(Json j) => SearchResult(
        services: [for (final e in (j['services'] as List? ?? const [])) e as Json],
        merchants: [for (final e in (j['merchants'] as List? ?? const [])) e as Json],
      );
  bool get isEmpty => services.isEmpty && merchants.isEmpty;
}

// =====================================================================
// المحرك المشترك للخدمات + حجز الملاعب (migration 0014)
// =====================================================================
const kServiceStatusLabels = <String, String>{
  'requested': 'بانتظار الرد',
  'accepted': 'مقبول',
  'rejected': 'مرفوض',
  'in_progress': 'جارٍ التنفيذ',
  'completed': 'مكتمل',
  'cancelled': 'ملغي',
};

class Pitch {
  final String id;
  final String merchantId;
  final String name;
  final String description;
  final int pricePerHour;
  final int minMinutes;
  final int openHour;
  final int closeHour;
  final int cancelBeforeHours;
  final String cancellationPolicy;
  final bool isActive;
  const Pitch({
    required this.id,
    required this.merchantId,
    required this.name,
    required this.description,
    required this.pricePerHour,
    required this.minMinutes,
    required this.openHour,
    required this.closeHour,
    required this.cancelBeforeHours,
    required this.cancellationPolicy,
    required this.isActive,
  });
  factory Pitch.fromJson(Json j) => Pitch(
        id: j['id'] as String,
        merchantId: j['merchant_id'] as String,
        name: _s(j['name_ar']),
        description: _s(j['description']),
        pricePerHour: _i(j['price_per_hour']),
        minMinutes: _i(j['min_minutes']),
        openHour: _i(j['open_hour']),
        closeHour: _i(j['close_hour']),
        cancelBeforeHours: _i(j['cancel_before_hours']),
        cancellationPolicy: _s(j['cancellation_policy']),
        isActive: j['is_active'] as bool? ?? false,
      );
}

/// طلب خدمة موحد (حجز ملعب حالياً، وغيره لاحقاً)
class ServiceRequest {
  final String id;
  final String serviceId;
  final String customerId;
  final String providerId;
  final String status;
  final Json payload;
  final int amount;
  final String rejectReason;
  final String cancelReason;
  final DateTime createdAt;
  const ServiceRequest({
    required this.id,
    required this.serviceId,
    required this.customerId,
    required this.providerId,
    required this.status,
    required this.payload,
    required this.amount,
    required this.rejectReason,
    required this.cancelReason,
    required this.createdAt,
  });
  factory ServiceRequest.fromJson(Json j) => ServiceRequest(
        id: j['id'] as String,
        serviceId: _s(j['service_id']),
        customerId: _s(j['customer_id']),
        providerId: _s(j['provider_id']),
        status: _s(j['status']),
        payload: (j['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
        amount: _i(j['amount']),
        rejectReason: _s(j['reject_reason']),
        cancelReason: _s(j['cancel_reason']),
        createdAt: _t(j['created_at']),
      );

  String get statusLabel => kServiceStatusLabels[status] ?? status;
  DateTime? get startsAt => payload['starts_at'] == null ? null : DateTime.parse(payload['starts_at'] as String).toLocal();
  DateTime? get endsAt => payload['ends_at'] == null ? null : DateTime.parse(payload['ends_at'] as String).toLocal();
  String get placeName => (payload['pitch_name'] as String?) ?? '';
}

/// أسماء أنواع النشاط بالعربية (تُستخدم في اختيار النوع من لوحة الإدارة)
const kBusinessTypeLabels = <String, String>{
  'store': 'متجر',
  'restaurant': 'مطعم',
  'provider': 'مقدم خدمة',
  'pitch_owner': 'صاحب ملعب خماسي',
  'venue': 'صالة',
  'library': 'مكتبة',
  'institute': 'معهد',
  'photographer': 'مصور',
  'technician': 'فني',
  'employer': 'صاحب عمل',
  'maintenance_center': 'مركز صيانة',
  'rental_center': 'مركز تأجير',
  'travel_agency': 'شركة سياحة',
  'clinic': 'عيادة طبية',
  'print_shop': 'مطبعة',
  'mobile_repair': 'صيانة موبايلات',
  'cleaning_company': 'شركة تنظيف',
  'transport_company': 'شركة نقل',
};

/// نشاط من جدول business_activities (يديره الأدمن). kBusinessTypeLabels احتياطي إذا تعذّر التحميل.
class BusinessActivity {
  final String key;
  final String label;
  final String groupName;
  final int sort;
  final bool isActive;

  const BusinessActivity({required this.key, required this.label, required this.groupName, required this.sort, required this.isActive});

  factory BusinessActivity.fromJson(Json j) => BusinessActivity(
        key: j['key'] as String,
        label: j['label'] as String,
        groupName: (j['group_name'] as String?) ?? 'أنشطة أخرى',
        sort: (j['sort'] as num?)?.toInt() ?? 0,
        isActive: j['is_active'] as bool? ?? true,
      );

  /// الاحتياطي: نفس الأنشطة الحالية إذا تعذّر الاتصال
  static List<BusinessActivity> fallback() => [
        for (final e in kBusinessTypeLabels.entries) BusinessActivity(key: e.key, label: e.value, groupName: 'أنشطة', sort: 0, isActive: true),
      ];
}

/// سبب إلغاء رحلة (للزبون أو للسائق). يُدار من قاعدة البيانات.
class CancelReason {
  final String id;
  final String party;
  final String label;
  final bool needsNote;
  final int sort;

  const CancelReason({required this.id, required this.party, required this.label, required this.needsNote, required this.sort});

  factory CancelReason.fromJson(Json j) => CancelReason(
        id: j['id'] as String,
        party: j['party'] as String,
        label: j['label'] as String,
        needsNote: j['needs_note'] as bool? ?? false,
        sort: (j['sort'] as num?)?.toInt() ?? 0,
      );
}

/// إيقاف مؤقت لحساب: الزبون عن طلب الرحلات، أو السائق عن استقبال الطلبات.
class UserRestriction {
  final String id;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String reason;

  const UserRestriction({required this.id, required this.kind, required this.startsAt, required this.endsAt, required this.reason});

  bool get isCustomer => kind == 'customer_rides';
  Duration get remaining => endsAt.difference(DateTime.now());
  bool get isActive => remaining > Duration.zero;

  factory UserRestriction.fromJson(Json j) => UserRestriction(
        id: j['id'] as String,
        kind: j['kind'] as String,
        startsAt: DateTime.parse(j['starts_at'] as String).toLocal(),
        endsAt: DateTime.parse(j['ends_at'] as String).toLocal(),
        reason: (j['reason'] as String?) ?? '',
      );
}
