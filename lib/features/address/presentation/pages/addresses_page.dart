import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/address.dart';
import '../../../../core/providers/firebase_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'add_edit_address_page.dart';

class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key});

  @override
  State<AddressesPage> createState() => _AddressesPageState();
}

class _AddressesPageState extends State<AddressesPage> {
  List<Address> _addresses = [];
  bool _isLoading = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Consumer<FirebaseProvider>(
      builder: (context, firebaseProvider, child) {
        // If user is not authenticated, show empty state
        if (!firebaseProvider.isAuthenticated) {
          return Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            appBar: CustomAppBar(title: l10n.addresses),
            body: _buildEmptyState(l10n),
          );
        }

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: CustomAppBar(
            title: l10n.addresses,
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _addresses.isEmpty
                  ? _buildEmptyState(l10n)
                  : _buildAddressesList(l10n, firebaseProvider),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _navigateToAddEditAddress(firebaseProvider),
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.add, color: AppColors.white),
          ),
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    // Use post-frame callback to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAddresses();
    });
  }

  Widget _buildAddressCard(Address address, AppLocalizations l10n,
      FirebaseProvider firebaseProvider) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: address.isDefault ? AppColors.primary : AppColors.border,
          width: address.isDefault ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with title and default badge
            Row(
              children: [
                Expanded(
                  child: Text(
                    address.title,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodyMedium?.color,
                    ),
                  ),
                ),
                if (address.isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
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
            ),
            const SizedBox(height: 12),
            // Address details
            Text(
              address.fullName,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w500,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              address.phoneNumber,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              address.fullAddress,
              style: AppTextStyles.bodyMedium.copyWith(
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            if (address.instructions != null &&
                address.instructions!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        address.instructions!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.primary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    text: l10n.editAddress,
                    onPressed: () => _navigateToAddEditAddress(firebaseProvider,
                        address: address),
                    type: ButtonType.outline,
                    height: 40,
                  ),
                ),
                const SizedBox(width: 12),
                if (!address.isDefault)
                  Expanded(
                    child: CustomButton(
                      text: l10n.makeDefault,
                      onPressed: () => _setAsDefault(address, firebaseProvider),
                      height: 40,
                    ),
                  ),
                const SizedBox(width: 12),
                IconButton(
                  onPressed: () =>
                      _deleteAddress(address, l10n, firebaseProvider),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressesList(
      AppLocalizations l10n, FirebaseProvider firebaseProvider) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _addresses.length,
      itemBuilder: (context, index) {
        final address = _addresses[index];
        return _buildAddressCard(address, l10n, firebaseProvider);
      },
    );
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 80,
              color: AppColors.textSecondary.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.noAddresses,
              style: AppTextStyles.headlineSmall.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.noAddressesMessage,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            CustomButton(
              text: l10n.addYourFirstAddress,
              onPressed: () => _navigateToAddEditAddress(
                  Provider.of<FirebaseProvider>(context, listen: false)),
              width: 200,
            ),
          ],
        ),
      ),
    );
  }

  void _deleteAddress(Address address, AppLocalizations l10n,
      FirebaseProvider firebaseProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteAddress),
        content: Text(l10n.deleteAddressConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              try {
                await firebaseProvider.deleteAddress(address.id);
                setState(() {
                  _addresses.removeWhere((a) => a.id == address.id);
                });

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(l10n.addressDeleted),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error deleting address: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            child: Text(
              l10n.delete,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  void _loadAddresses() async {
    final firebaseProvider =
        Provider.of<FirebaseProvider>(context, listen: false);

    setState(() {
      _isLoading = true;
    });

    // Only load addresses if user is authenticated
    if (firebaseProvider.isAuthenticated) {
      try {
        final addresses = await firebaseProvider.getUserAddresses();
        setState(() {
          _addresses = addresses;
          _isLoading = false;
        });
      } catch (e) {
        setState(() {
          _addresses = [];
          _isLoading = false;
        });
        print('Error loading addresses: $e');
      }
    } else {
      setState(() {
        _addresses = [];
        _isLoading = false;
      });
    }
  }

  void _navigateToAddEditAddress(FirebaseProvider firebaseProvider,
      {Address? address}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddEditAddressPage(address: address),
      ),
    );

    if (result != null) {
      _loadAddresses();
    }
  }

  void _setAsDefault(Address address, FirebaseProvider firebaseProvider) async {
    try {
      // Remove default from all addresses
      for (final addr in _addresses) {
        if (addr.isDefault && addr.id != address.id) {
          await firebaseProvider.updateAddress(addr.copyWith(isDefault: false));
        }
      }

      // Set the selected address as default
      await firebaseProvider.updateAddress(address.copyWith(isDefault: true));

      setState(() {
        // Update local state
        for (int i = 0; i < _addresses.length; i++) {
          _addresses[i] = _addresses[i].copyWith(isDefault: false);
        }
        final index = _addresses.indexWhere((a) => a.id == address.id);
        if (index != -1) {
          _addresses[index] = _addresses[index].copyWith(isDefault: true);
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.addressSetAsDefault),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error setting default address: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
