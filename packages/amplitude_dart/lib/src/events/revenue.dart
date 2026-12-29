import 'base_event.dart';

/// Builder for a revenue event.
///
/// ```dart
/// amplitude.revenue(Revenue()
///   ..productId = 'sku_1'
///   ..price = 3.99
///   ..quantity = 2);
/// ```
class Revenue {
  static const String revenueProductId = r'$productId';
  static const String revenueQuantity = r'$quantity';
  static const String revenuePrice = r'$price';
  static const String revenueTypeKey = r'$revenueType';
  static const String revenueCurrency = r'$currency';
  static const String revenueReceipt = r'$receipt';
  static const String revenueReceiptSig = r'$receiptSig';
  static const String revenueKey = r'$revenue';

  String? _productId;
  int _quantity = 1;

  /// The product id. Empty values are ignored.
  String? get productId => _productId;
  set productId(String? value) {
    if (value != null && value.isNotEmpty) _productId = value;
  }

  /// Quantity, defaults to 1. Non-positive values are ignored.
  int get quantity => _quantity;
  set quantity(int value) {
    if (value > 0) _quantity = value;
  }

  /// The price (required).
  double? price;
  String? revenueType;

  /// 3 letter currency code.
  String? currency;
  String? receipt;
  String? receiptSig;
  Map<String, Object?>? properties;

  /// The revenue amount.
  double? revenue;

  /// Sets the receipt and signature, both required to verify the revenue.
  Revenue setReceipt(String receipt, String receiptSignature) {
    this.receipt = receipt;
    receiptSig = receiptSignature;
    return this;
  }

  bool isValid() => price != null;

  RevenueEvent toRevenueEvent() {
    final props = <String, Object?>{...?properties};
    if (productId != null) props[revenueProductId] = productId;
    props[revenueQuantity] = quantity;
    if (price != null) props[revenuePrice] = price;
    if (revenueType != null) props[revenueTypeKey] = revenueType;
    if (currency != null) props[revenueCurrency] = currency;
    if (receipt != null) props[revenueReceipt] = receipt;
    if (receiptSig != null) props[revenueReceiptSig] = receiptSig;
    if (revenue != null) props[revenueKey] = revenue;
    return RevenueEvent()..eventProperties = props;
  }
}
