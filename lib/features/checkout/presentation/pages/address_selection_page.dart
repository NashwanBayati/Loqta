import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'checkout_page.dart';

class AddressSelectionPage extends StatefulWidget {
  const AddressSelectionPage({Key? key}) : super(key: key);

  @override
  State<AddressSelectionPage> createState() => _AddressSelectionPageState();
}

class _AddressSelectionPageState extends State<AddressSelectionPage> {
  List<Address> _addresses = [];
  Address? _selectedAddress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: CustomAppBar(
        title: l10n.selectAddress,
        actions: [
          TextButton(
            onPressed: _addNewAddress,
            child: Text(
              l10n.addNew,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _addresses.isEmpty
                ? _buildEmptyState(l10n)
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _addresses.length,
                    itemBuilder: (context, index) {
                      final address = _addresses[index];
                      return _buildAddressCard(address, l10n);
                    },
                  ),
          ),

          // Select Button
          if (_addresses.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                border: const Border(
                  top: BorderSide(color: AppColors.border),
                ),
              ),
              child: CustomButton(
                text: l10n.selectAddress,
                onPressed: _selectedAddress != null ? _selectAddress : null,
                width: double.infinity,
              ),
            ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  void _addNewAddress() {
    // TODO: Navigate to add new address page
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.addNewAddress),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  Widget _buildAddressCard(Address address, AppLocalizations l10n) {
    final isSelected = _selectedAddress?.id == address.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.border,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: RadioListTile<Address>(
        value: address,
        groupValue: _selectedAddress,
        onChanged: (value) {
          setState(() {
            _selectedAddress = value;
          });
        },
        title: Row(
          children: [
            Text(
              address.name,
              style: AppTextStyles.bodyLarge.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            if (address.isDefault) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  l10n.defaultAddress,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              address.address,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              address.phone,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        secondary: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _editAddress(address);
            } else if (value == 'delete') {
              _deleteAddress(address);
            } else if (value == 'default') {
              _setAsDefault(address);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  const Icon(Icons.edit, size: 16),
                  const SizedBox(width: 8),
                  Text(l10n.edit),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'default',
              child: Row(
                children: [
                  const Icon(Icons.star, size: 16),
                  const SizedBox(width: 8),
                  Text(l10n.setAsDefault),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  const Icon(Icons.delete, size: 16, color: AppColors.error),
                  const SizedBox(width: 8),
                  Text(
                    l10n.delete,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ],
              ),
            ),
          ],
        ),
        activeColor: AppColors.primary,
      ),
    );
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.location_off_outlined,
            size: 80,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noAddressesFound,
            style: AppTextStyles.titleLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.addYourFirstAddress,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: l10n.addNewAddress,
            onPressed: _addNewAddress,
          ),
        ],
      ),
    );
  }

  void _deleteAddress(Address address) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.deleteAddress),
        content: Text(AppLocalizations.of(context)!.deleteAddressConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _addresses.remove(address);
                if (_selectedAddress?.id == address.id) {
                  _selectedAddress =
                      _addresses.isNotEmpty ? _addresses.first : null;
                }
              });
            },
            child: Text(
              AppLocalizations.of(context)!.delete,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  void _editAddress(Address address) {
    // TODO: Navigate to edit address page
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.editAddress),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _loadAddresses() {
    // Mock addresses - in real app, this would come from a service
    setState(() {
      _addresses = [
        Address(
          id: '1',
          name: 'John Doe',
          address: '123 Main Street, Apartment 4B\nNew York, NY 10001',
          phone: '+1 (555) 123-4567',
          isDefault: true,
        ),
        Address(
          id: '2',
          name: 'John Doe',
          address: '456 Oak Avenue, Unit 12\nBrooklyn, NY 11201',
          phone: '+1 (555) 987-6543',
          isDefault: false,
        ),
      ];
      _selectedAddress = _addresses.firstWhere((addr) => addr.isDefault);
    });
  }

  void _selectAddress() {
    if (_selectedAddress != null) {
      Navigator.pop(context, _selectedAddress);
    }
  }

  void _setAsDefault(Address address) {
    setState(() {
      _addresses = _addresses.map((addr) {
        return Address(
          id: addr.id,
          name: addr.name,
          address: addr.address,
          phone: addr.phone,
          isDefault: addr.id == address.id,
        );
      }).toList();
    });
  }
}
