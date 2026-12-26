/// Positive finite money entered through the existing IQD/USD numeric input.
/// Accept both decimal commas and clearly grouped English/European amounts so
/// a displayed example such as 35,000 IQD cannot be submitted as 35 IQD.
double? parseProductPublishPrice(String value) {
  var text = value.trim();
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(text)) {
    text = text.replaceAll(',', '');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+,\d+$').hasMatch(text)) {
    text = text.replaceAll('.', '').replaceAll(',', '.');
  } else {
    text = text.replaceAll(',', '.');
  }
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(text)) return null;
  final amount = double.tryParse(text);
  return amount != null && amount.isFinite && amount > 0 ? amount : null;
}

bool validProductPublishLocation(double? latitude, double? longitude) =>
    latitude != null && longitude != null && latitude.isFinite && longitude.isFinite &&
    latitude.abs() <= 90 && longitude.abs() <= 180 && !(latitude == 0 && longitude == 0);

/// Returns the first invalid step. Used again at confirmation so editing or
/// changes in permission/location cannot bypass a prior screen's validation.
int? invalidProductPublishStep({
  required List<String> imagePaths,
  required String name,
  required String description,
  required String category,
  required String price,
  required String currency,
  required String city,
  required String locationSource,
  required String deliveryMode,
  required bool deliveryByAgreement,
  required String deliveryPrice,
  required String deliveryCurrency,
}) {
  if (imagePaths.isEmpty || imagePaths.length > 3 || imagePaths.any((path) => path.trim().isEmpty)) return 0;
  if (name.trim().isEmpty || description.trim().isEmpty ||
      !(const {'cars', 'houses', 'clothes', 'electronics', 'home', 'other'}).contains(category)) return 1;
  if (parseProductPublishPrice(price) == null || !(const {'IQD', 'USD'}).contains(currency) ||
      city.trim().isEmpty || !(const {'home1', 'home2', 'current'}).contains(locationSource)) return 2;
  if (deliveryMode == 'delivery_available' && !deliveryByAgreement &&
      (deliveryPrice.trim().isNotEmpty && parseProductPublishPrice(deliveryPrice) == null ||
       !(const {'IQD', 'USD'}).contains(deliveryCurrency))) return 2;
  return null;
}
