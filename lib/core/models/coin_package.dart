class CoinPackage {
  final String packageId;
  final int coins;
  final double price;
  final int bonusCoins;
  final String currency;
  final String label;

  const CoinPackage({
    required this.packageId,
    required this.coins,
    required this.price,
    this.bonusCoins = 0,
    this.currency = 'USD',
    required this.label,
  });

  int get totalCoins => coins + bonusCoins;

  static const List<CoinPackage> defaultPackages = [
    CoinPackage(
      packageId: 'pkg_100',
      coins: 100,
      price: 0.99,
      bonusCoins: 0,
      label: '100 Coins',
    ),
    CoinPackage(
      packageId: 'pkg_600',
      coins: 600,
      price: 4.99,
      bonusCoins: 50,
      label: '600 + 50 Bonus Coins',
    ),
    CoinPackage(
      packageId: 'pkg_1300',
      coins: 1300,
      price: 9.99,
      bonusCoins: 200,
      label: '1300 + 200 Bonus Coins',
    ),
  ];
}
