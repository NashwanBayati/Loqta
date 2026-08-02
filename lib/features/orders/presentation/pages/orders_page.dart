import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../l10n/app_localizations.dart';
import 'order_details_page.dart';

class Order {
  final String id;
  OrderStatus status;
  final DateTime orderDate;
  final DateTime? deliveryDate;
  final double total;
  final List<OrderItem> items;
  final String shippingAddress;
  final String paymentMethod;

  Order({
    required this.id,
    required this.status,
    required this.orderDate,
    this.deliveryDate,
    required this.total,
    required this.items,
    required this.shippingAddress,
    required this.paymentMethod,
  });
}

class OrderItem {
  final String productName;
  final String productImage;
  final int quantity;
  final double price;
  final String size;
  final String color;

  OrderItem({
    required this.productName,
    required this.productImage,
    required this.quantity,
    required this.price,
    required this.size,
    required this.color,
  });
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({Key? key}) : super(key: key);

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

// Data Models
enum OrderStatus { processing, shipped, delivered, cancelled }

class _OrdersPageState extends State<OrdersPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Order> _orders = [];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.myOrders,
          style: AppTextStyles.titleLarge.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        elevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primary,
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadow.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.white.withValues(alpha: 0.8),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              labelPadding: const EdgeInsets.symmetric(horizontal: 8),
              labelStyle: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: AppTextStyles.bodyMedium,
              tabs: [
                Tab(text: l10n.all),
                Tab(text: l10n.processing),
                Tab(text: l10n.shipped),
                Tab(text: l10n.delivered),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOrdersList(_getOrdersByStatus(null), l10n),
          _buildOrdersList(_getOrdersByStatus(OrderStatus.processing), l10n),
          _buildOrdersList(_getOrdersByStatus(OrderStatus.shipped), l10n),
          _buildOrdersList(_getOrdersByStatus(OrderStatus.delivered), l10n),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadOrders();
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            size: 80,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.noOrdersFound,
            style: AppTextStyles.titleLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.startShoppingToSeeOrders,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: l10n.startShopping,
            onPressed: () {
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Order order, AppLocalizations l10n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _viewOrderDetails(order),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Order Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l10n.order} #${order.id}',
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(order.orderDate),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  _buildOrderStatusChip(order.status, l10n),
                ],
              ),

              const SizedBox(height: 16),

              // Order Items
              ...order.items.map((item) => _buildOrderItem(item)),

              const SizedBox(height: 16),

              // Divider
              Container(
                height: 1,
                color: AppColors.border.withOpacity(0.3),
              ),

              const SizedBox(height: 16),

              // Order Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.total,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '\$${order.total.toStringAsFixed(0)}',
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        if (order.status == OrderStatus.delivered)
                          CustomButton(
                            text: l10n.reorder,
                            onPressed: () => _reorder(order),
                            type: ButtonType.outline,
                            height: 40,
                          ),
                        if (order.status == OrderStatus.processing)
                          CustomButton(
                            text: l10n.cancel,
                            onPressed: () => _cancelOrder(order),
                            type: ButtonType.outline,
                            height: 40,
                          ),
                        CustomButton(
                          text: l10n.viewDetails,
                          onPressed: () => _viewOrderDetails(order),
                          height: 40,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderItem(OrderItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              image: DecorationImage(
                image: NetworkImage(item.productImage),
                fit: BoxFit.cover,
                onError: (exception, stackTrace) {
                  // Handle image loading error
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Qty: ${item.quantity} | Size: ${item.size} | Color: ${item.color}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '\$${item.price.toStringAsFixed(0)}',
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersList(List<Order> orders, AppLocalizations l10n) {
    if (orders.isEmpty) {
      return _buildEmptyState(l10n);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildOrderCard(order, l10n);
      },
    );
  }

  Widget _buildOrderStatusChip(OrderStatus status, AppLocalizations l10n) {
    Color color;
    String text;
    IconData icon;

    switch (status) {
      case OrderStatus.processing:
        color = AppColors.warning;
        text = l10n.processing;
        icon = Icons.schedule;
        break;
      case OrderStatus.shipped:
        color = AppColors.primary;
        text = l10n.shipped;
        icon = Icons.local_shipping;
        break;
      case OrderStatus.delivered:
        color = AppColors.success;
        text = l10n.delivered;
        icon = Icons.check_circle;
        break;
      case OrderStatus.cancelled:
        color = AppColors.error;
        text = l10n.cancelled;
        icon = Icons.cancel;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _cancelOrder(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.cancelOrder),
        content: Text(AppLocalizations.of(context)!.cancelOrderConfirmation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                order.status = OrderStatus.cancelled;
              });
            },
            child: Text(
              AppLocalizations.of(context)!.confirm,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  List<Order> _getOrdersByStatus(OrderStatus? status) {
    if (status == null) return _orders;
    return _orders.where((order) => order.status == status).toList();
  }

  void _loadOrders() {
    // Mock orders - in real app, this would come from a service
    setState(() {
      _orders = [
        Order(
          id: 'ORD-001',
          status: OrderStatus.delivered,
          orderDate: DateTime.now().subtract(const Duration(days: 5)),
          deliveryDate: DateTime.now().subtract(const Duration(days: 2)),
          total: 1250.0,
          items: [
            OrderItem(
              productName: 'Regular Fit Slogan',
              productImage:
                  'https://images.unsplash.com/photo-1521572163474-6864f9cf17ab?w=400',
              quantity: 2,
              price: 1190.0,
              size: 'M',
              color: 'Black',
            ),
          ],
          shippingAddress: '123 Main Street, Apartment 4B\nNew York, NY 10001',
          paymentMethod: 'Cash on Delivery',
        ),
        Order(
          id: 'ORD-002',
          status: OrderStatus.shipped,
          orderDate: DateTime.now().subtract(const Duration(days: 3)),
          deliveryDate: DateTime.now().add(const Duration(days: 2)),
          total: 2500.0,
          items: [
            OrderItem(
              productName: 'Classic Denim Jacket',
              productImage:
                  'https://images.unsplash.com/photo-1544022613-e87ca75a784a?w=400',
              quantity: 1,
              price: 2500.0,
              size: 'L',
              color: 'Blue',
            ),
          ],
          shippingAddress: '456 Oak Avenue, Unit 12\nBrooklyn, NY 11201',
          paymentMethod: 'Cash on Delivery',
        ),
        Order(
          id: 'ORD-003',
          status: OrderStatus.processing,
          orderDate: DateTime.now().subtract(const Duration(days: 1)),
          deliveryDate: DateTime.now().add(const Duration(days: 5)),
          total: 1800.0,
          items: [
            OrderItem(
              productName: 'Elegant Summer Dress',
              productImage:
                  'https://images.unsplash.com/photo-1595777457583-95e059d581b8?w=400',
              quantity: 1,
              price: 1800.0,
              size: 'M',
              color: 'Pink',
            ),
          ],
          shippingAddress: '123 Main Street, Apartment 4B\nNew York, NY 10001',
          paymentMethod: 'Cash on Delivery',
        ),
        Order(
          id: 'ORD-004',
          status: OrderStatus.cancelled,
          orderDate: DateTime.now().subtract(const Duration(days: 7)),
          deliveryDate: null,
          total: 800.0,
          items: [
            OrderItem(
              productName: 'Kids Colorful T-Shirt',
              productImage:
                  'https://images.unsplash.com/photo-1503341504253-dff4815485f1?w=400',
              quantity: 1,
              price: 800.0,
              size: '6Y',
              color: 'Red',
            ),
          ],
          shippingAddress: '123 Main Street, Apartment 4B\nNew York, NY 10001',
          paymentMethod: 'Cash on Delivery',
        ),
      ];
    });
  }

  void _reorder(Order order) {
    // TODO: Implement reorder functionality
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.itemsAddedToCart),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _viewOrderDetails(Order order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderDetailsPage(order: order),
      ),
    );
  }
}
