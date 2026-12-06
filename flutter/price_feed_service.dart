import 'dart:convert';
import 'package:http/http.dart' as http;

class GroceryPrice {
  final String retailer;
  final String name;
  final String quantity;
  final double regularPrice;
  final double displayedPrice;
  final double? loyaltyPrice;
  final String observedAt;
  final String? region;
  final String sourceUrl;
  final String availability;

  const GroceryPrice({
    required this.retailer,
    required this.name,
    required this.quantity,
    required this.regularPrice,
    required this.displayedPrice,
    required this.observedAt,
    required this.sourceUrl,
    required this.availability,
    this.loyaltyPrice,
    this.region,
  });

  factory GroceryPrice.fromJson(Map<String, dynamic> json) => GroceryPrice(
        retailer: json['retailer'] as String? ?? 'Bilinmeyen market',
        name: json['name'] as String? ?? '',
        quantity: json['quantity'] as String? ?? '',
        regularPrice: (json['regularPrice'] as num?)?.toDouble() ?? 0,
        displayedPrice: (json['displayedPrice'] as num?)?.toDouble() ?? 0,
        loyaltyPrice: (json['loyaltyPrice'] as num?)?.toDouble(),
        observedAt: json['observedAt'] as String? ?? '',
        region: json['region'] as String?,
        sourceUrl: json['sourceUrl'] as String? ?? '',
        availability: json['availability'] as String? ?? 'unknown',
      );

  bool get isFresh => availability == 'page_price_visible';
}

class GroceryPriceFeed {
  final String? updatedAt;
  final List<GroceryPrice> items;

  const GroceryPriceFeed({required this.updatedAt, required this.items});

  factory GroceryPriceFeed.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    if (rawItems is! List) {
      throw const FormatException('Fiyat dosyasında items listesi bulunamadı.');
    }
    return GroceryPriceFeed(
      updatedAt: json['updatedAt'] as String?,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(GroceryPrice.fromJson)
          .toList(growable: false),
    );
  }
}

class GroceryPriceService {
  GroceryPriceService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const feedUrl = String.fromEnvironment('ISPANAK_PRICE_FEED_URL');

  Future<GroceryPriceFeed> load() async {
    if (feedUrl.isEmpty) {
      throw StateError(
        'ISPANAK_PRICE_FEED_URL tanımlı değil. GitHub deposundaki prices.json adresini --dart-define ile verin.',
      );
    }
    final uri = Uri.tryParse(feedUrl);
    if (uri == null || uri.scheme != 'https') {
      throw const FormatException('Fiyat akışı HTTPS adresi olmalıdır.');
    }
    final response = await _client.get(
      uri,
      headers: const {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('Fiyat servisi HTTP ${response.statusCode} döndürdü.');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Fiyat akışı JSON nesnesi değil.');
    }
    return GroceryPriceFeed.fromJson(decoded);
  }

  void dispose() => _client.close();
}
