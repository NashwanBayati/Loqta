import 'package:flutter/material.dart';
import 'package:nba_markt/core/models/service_cv_data.dart';
import 'package:nba_markt/core/theme/app_colors.dart';

class ServiceCvFormWidget extends StatefulWidget {
  final Function(ServiceCvData) onSubmit;

  const ServiceCvFormWidget({
    Key? key,
    required this.onSubmit,
  }) : super(key: key);

  @override
  State<ServiceCvFormWidget> createState() => _ServiceCvFormWidgetState();
}

class _ServiceCvFormWidgetState extends State<ServiceCvFormWidget> {
  late ServiceCvData cvData;
  late PageController pageController;
  int currentPage = 0;

  final fullNameController = TextEditingController();
  final phoneNumberController = TextEditingController();
  final serviceTitleController = TextEditingController();

  @override
  void initState() {
    super.initState();
    cvData = ServiceCvData();
    pageController = PageController();

    // Add listeners to update button state
    fullNameController.addListener(() => setState(() {}));
    phoneNumberController.addListener(() => setState(() {}));
    serviceTitleController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    fullNameController.dispose();
    phoneNumberController.dispose();
    serviceTitleController.dispose();
    pageController.dispose();
    super.dispose();
  }

  void nextPage() {
    if (currentPage < 2) {
      pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void previousPage() {
    if (currentPage > 0) {
      pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  bool isCurrentPageValid() {
    switch (currentPage) {
      case 0: // Personal Info
        return fullNameController.text.trim().isNotEmpty &&
            phoneNumberController.text.trim().isNotEmpty &&
            cvData.province != null;
      case 1: // Service Details
        return cvData.serviceCategory != null &&
            serviceTitleController.text.trim().isNotEmpty &&
            cvData.priceOption != null &&
            cvData.duration != null;
      case 2: // Contact
        return cvData.allowPhone ||
            cvData.allowWhatsApp ||
            cvData.allowTelegram;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'ملء نموذج الخدمة',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Page Indicator
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'الصفحة ${currentPage + 1} من 3',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Row(
                  children: List.generate(3, (index) {
                    return Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: index <= currentPage
                            ? AppColors.primary
                            : AppColors.primary.withOpacity(0.3),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),

          // Form Pages
          Expanded(
            child: PageView(
              controller: pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  currentPage = index;
                });
              },
              children: [
                // Page 1: Personal Info
                _buildPersonalInfoPage(),
                // Page 2: Service Details
                _buildServiceDetailsPage(),
                // Page 3: Contact
                _buildContactPage(),
              ],
            ),
          ),

          // Navigation Buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (currentPage > 0)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('رجوع'),
                    onPressed: previousPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary.withOpacity(0.7),
                    ),
                  )
                else
                  const SizedBox(width: 100),
                if (currentPage < 2)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('التالي'),
                    onPressed: isCurrentPageValid() ? nextPage : null,
                  )
                else
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('إكمال'),
                    onPressed: isCurrentPageValid()
                        ? () {
                            cvData.fullName = fullNameController.text;
                            cvData.phoneNumber = phoneNumberController.text;
                            cvData.serviceTitle = serviceTitleController.text;
                            widget.onSubmit(cvData);
                            Navigator.pop(context);
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoPage() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'البيانات الشخصية',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),

            // Full Name
            TextFormField(
              controller: fullNameController,
              decoration: InputDecoration(
                labelText: 'الاسم الكامل',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.person),
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 16),

            // Phone
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '+964',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: phoneNumberController,
                    decoration: InputDecoration(
                      labelText: 'رقم الهاتف',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      prefixIcon: const Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                    textDirection: TextDirection.ltr,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Province (Personal)
            DropdownButtonFormField<String>(
              value: cvData.province,
              items: iraqProvinces.map((p) {
                return DropdownMenuItem(value: p, child: Text(p));
              }).toList(),
              onChanged: (value) {
                setState(() {
                  cvData.province = value;
                  cvData.city = null;
                  cvData.district = null;
                });
              },
              decoration: InputDecoration(
                labelText: 'المحافظة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // City (Personal)
            if (cvData.province != null)
              DropdownButtonFormField<String>(
                value: cvData.city,
                items: (iraqProvincesCities[cvData.province] ?? []).map((c) {
                  return DropdownMenuItem(value: c, child: Text(c));
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    cvData.city = value;
                  });
                },
                decoration: InputDecoration(
                  labelText: 'المدينة / الناحية',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceDetailsPage() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'تفاصيل الخدمة',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),

            // Service Category
            DropdownButtonFormField<String>(
              value: cvData.serviceCategory,
              items: serviceCategories.keys.map((c) {
                return DropdownMenuItem(value: c, child: Text(c));
              }).toList(),
              onChanged: (value) {
                setState(() {
                  cvData.serviceCategory = value;
                  cvData.serviceTitle = null;
                });
              },
              decoration: InputDecoration(
                labelText: 'فئة الخدمة',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Service Title
            TextFormField(
              controller: serviceTitleController,
              decoration: InputDecoration(
                labelText: 'اسم الخدمة (مثال: كهربائي منازل، سباك)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.work),
              ),
              textDirection: TextDirection.rtl,
            ),
            const SizedBox(height: 16),

            // Description Templates (Checkboxes)
            Text(
              'الوصف (اختر ما ينطبق)',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            ...serviceDescriptionTemplates.map((desc) {
              bool isSelected =
                  cvData.selectedDescriptions?.contains(desc) ?? false;
              return CheckboxListTile(
                title: Text(desc),
                value: isSelected,
                onChanged: (checked) {
                  setState(() {
                    cvData.selectedDescriptions ??= [];
                    if (checked == true) {
                      cvData.selectedDescriptions!.add(desc);
                    } else {
                      cvData.selectedDescriptions!.remove(desc);
                    }
                  });
                },
                contentPadding: EdgeInsets.zero,
              );
            }).toList(),
            const SizedBox(height: 16),

            // Price Option
            DropdownButtonFormField<String>(
              value: cvData.priceOption,
              items: servicePriceOptions.map((p) {
                return DropdownMenuItem(value: p, child: Text(p));
              }).toList(),
              onChanged: (value) {
                setState(() {
                  cvData.priceOption = value;
                });
              },
              decoration: InputDecoration(
                labelText: 'خيار السعر',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Duration
            DropdownButtonFormField<String>(
              value: cvData.duration,
              items: serviceDurationOptions.map((d) {
                return DropdownMenuItem(value: d, child: Text(d));
              }).toList(),
              onChanged: (value) {
                setState(() {
                  cvData.duration = value;
                });
              },
              decoration: InputDecoration(
                labelText: 'مدة التنفيذ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactPage() {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'طرق التواصل',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),

            // Phone Call
            CheckboxListTile(
              title: const Text('استقبال اتصالات هاتفية'),
              value: cvData.allowPhone,
              onChanged: (checked) {
                setState(() {
                  cvData.allowPhone = checked ?? false;
                });
              },
            ),
            const SizedBox(height: 8),

            // WhatsApp
            CheckboxListTile(
              title: const Text('WhatsApp'),
              value: cvData.allowWhatsApp,
              onChanged: (checked) {
                setState(() {
                  cvData.allowWhatsApp = checked ?? false;
                });
              },
            ),
            const SizedBox(height: 8),

            // Telegram
            CheckboxListTile(
              title: const Text('Telegram'),
              value: cvData.allowTelegram,
              onChanged: (checked) {
                setState(() {
                  cvData.allowTelegram = checked ?? false;
                });
              },
            ),
            const SizedBox(height: 24),

            // Summary
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الملخص:',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${cvData.fullName?.isNotEmpty == true ? cvData.fullName : "الاسم الكامل"}\n'
                    '${cvData.serviceTitle ?? "الخدمة"}\n'
                    '${cvData.city ?? "الموقع"}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
