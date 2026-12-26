import 'package:flutter_test/flutter_test.dart';
import 'package:nba_markt/features/product/presentation/widgets/product_publish_validation.dart';

void main() {
  test('money supports the displayed IQD example and decimal USD; rejects invalid values', () {
    expect(parseProductPublishPrice('35,000'), 35000);
    expect(parseProductPublishPrice('35000'), 35000);
    expect(parseProductPublishPrice('1,250.50'), 1250.5);
    expect(parseProductPublishPrice('1.250,50'), 1250.5);
    expect(parseProductPublishPrice('3,50'), 3.5);
    expect(parseProductPublishPrice('2.50'), 2.5);
    for (final value in ['', '0', '-1', 'NaN', 'Infinity', '1e100', '2..3']) {
      expect(parseProductPublishPrice(value), isNull, reason: value);
    }
  });

  test('location must be complete, finite and within geographic limits', () {
    expect(validProductPublishLocation(33.3,44.4), isTrue);
    expect(validProductPublishLocation(null,44.4), isFalse);
    expect(validProductPublishLocation(33.3,null), isFalse);
    expect(validProductPublishLocation(0,0), isFalse);
    expect(validProductPublishLocation(double.nan,44.4), isFalse);
    expect(validProductPublishLocation(91,44.4), isFalse);
    expect(validProductPublishLocation(33.3,181), isFalse);
  });

  test('full validation returns earliest invalid step and retains optional delivery price', () {
    int? validate({List<String> photo = const ['a'], String name='Name', String description='Description',
      String price='35,000', String source='home1', String delivery='delivery_available',
      bool agreed=false, String deliveryPrice='4.50'}) => invalidProductPublishStep(
      imagePaths:photo, name:name, description:description, category:'electronics', price:price,
      currency:'IQD', city:'Baghdad', locationSource:source, deliveryMode:delivery,
      deliveryByAgreement:agreed, deliveryPrice:deliveryPrice, deliveryCurrency:'USD');
    expect(validate(), isNull);
    expect(validate(photo:[]),0);
    expect(validate(photo:['a','b','c','d']),0);
    expect(validate(photo:[' ']),0);
    expect(validate(name:''),1);
    expect(validate(description:' '),1);
    expect(validate(price:'0'),2);
    expect(validate(source:'unknown'),2);
    expect(validate(deliveryPrice:'bad'),2);
    expect(validate(deliveryPrice:'bad',agreed:true),isNull);
    expect(validate(deliveryPrice:''),isNull);
    expect(validate(deliveryPrice:'bad',delivery:'no_delivery'),isNull);
  });
}
