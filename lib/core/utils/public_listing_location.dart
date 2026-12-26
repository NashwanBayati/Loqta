/// Public listings use a roughly five-kilometre grid rather than a private
/// GPS point. Exact home/work/current GPS is for explicitly confirmed chat
/// shares; existing listing documents are not silently migrated.
double? approximatePublicCoordinate(double? coordinate, {required bool latitude}) {
  if (coordinate == null || !coordinate.isFinite ||
      coordinate.abs() > (latitude ? 90 : 180)) return null;
  final point = (coordinate * 20).round() / 20;
  return point == 0 ? 0.0 : point;
}
