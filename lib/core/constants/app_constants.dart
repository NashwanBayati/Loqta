class AppConstants {
  // App Information
  static const String appName = 'LOQTA';
  static const String appVersion = '1.0.0';

  // API Constants
  static const String baseUrl = 'https://api.example.com';
  static const int connectionTimeout = 30000;
  static const int receiveTimeout = 30000;

  // Storage Keys
  static const String userTokenKey = 'user_token';
  static const String userDataKey = 'user_data';
  static const String cartDataKey = 'cart_data';
  static const String favoritesKey = 'favorites';
  static const String addressesKey = 'addresses';

  // Validation Constants
  static const int minPasswordLength = 6;
  static const int maxPasswordLength = 50;
  static const int minNameLength = 2;
  static const int maxNameLength = 50;
  static const int maxDescriptionLength = 500;

  // UI Constants
  static const double defaultPadding = 16.0;
  static const double smallPadding = 8.0;
  static const double largePadding = 24.0;
  static const double defaultRadius = 8.0;
  static const double largeRadius = 12.0;
  static const double defaultElevation = 2.0;

  // Animation Durations
  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 300);
  static const Duration longAnimation = Duration(milliseconds: 500);

  // Pagination
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;

  // Image Constants
  static const double productImageHeight = 200.0;
  static const double productImageWidth = 150.0;
  static const double avatarSize = 40.0;
  static const double largeAvatarSize = 80.0;

  // Order Status
  static const String orderPending = 'pending';
  static const String orderProcessing = 'processing';
  static const String orderShipped = 'shipped';
  static const String orderDelivered = 'delivered';
  static const String orderCancelled = 'cancelled';

  // Payment Methods
  static const String cashOnDelivery = 'cash_on_delivery';

  // Categories
  static const List<String> defaultCategories = [
    'All',
    'Electronics',
    'Home & Garden',
    'Sports',
    'Books',
    'Health',
    'Beauty',
    'Toys',
  ];

  // Error Messages
  static const String networkError = 'Network connection error';
  static const String serverError = 'Server error occurred';
  static const String unknownError = 'An unknown error occurred';
  static const String invalidCredentials = 'Invalid email or password';
  static const String emailAlreadyExists = 'Email already exists';
  static const String weakPassword = 'Password is too weak';
  static const String invalidEmail = 'Please enter a valid email';
  static const String requiredField = 'This field is required';

  // Success Messages
  static const String loginSuccess = 'Login successful';
  static const String signupSuccess = 'Account created successfully';
  static const String passwordResetSuccess = 'Password reset email sent';
  static const String profileUpdated = 'Profile updated successfully';
  static const String addressAdded = 'Address added successfully';
  static const String orderPlaced = 'Order placed successfully';
}
