import 'package:flutter/material.dart';
import '../pages/product_upload_page.dart';

/// Legacy entry point now delegates to the single, authenticated listing form.
/// The old implementation wrote incomplete products and unscoped image paths.
class ProductPostForm extends StatelessWidget {
  const ProductPostForm({super.key});
  @override
  Widget build(BuildContext context) => const ProductUploadPage();
}
