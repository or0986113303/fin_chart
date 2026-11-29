import 'listing.dart';

/// What a sorted list is ordered by.
enum SortKey { name, price, change }

/// The order a list is shown in: its manual order ([key] null) or sorted by
/// [key], ascending or [descending]. A sort never rewrites the manual order.
final class ListSort {
  const ListSort(this.key, {this.descending = false});

  /// The manual order.
  static const ListSort manual = ListSort(null);

  /// Every choice of the sort menu, in menu order.
  static const List<ListSort> values = [
    manual,
    ListSort(SortKey.name),
    ListSort(SortKey.name, descending: true),
    ListSort(SortKey.price),
    ListSort(SortKey.price, descending: true),
    ListSort(SortKey.change),
    ListSort(SortKey.change, descending: true),
  ];

  /// `null` for the manual order.
  final SortKey? key;

  /// Ignored when [key] is null.
  final bool descending;

  bool get isManual => key == null;

  /// `manual`, `name-asc`, `name-desc`, `price-asc`, `price-desc`,
  /// `change-asc` or `change-desc`.
  String get storageForm {
    final k = key;
    if (k == null) {
      return 'manual';
    }
    return '${k.name}-${descending ? 'desc' : 'asc'}';
  }

  /// The sort of a [storageForm], or null for any other text.
  static ListSort? parse(String text) {
    for (final sort in values) {
      if (sort.storageForm == text) {
        return sort;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ListSort &&
      other.key == key &&
      (key == null || other.descending == descending);

  @override
  int get hashCode => key == null ? 0 : Object.hash(key, descending);

  @override
  String toString() => 'ListSort($storageForm)';
}

/// [manual] in the order of [sort]: unchanged for the manual order,
/// otherwise a stable sort (ties keep the manual order) with names compared
/// ignoring case; symbols without a price or change come last, in manual
/// order, in both directions.
List<String> sortSymbols(
  List<String> manual,
  ListSort sort,
  Map<String, double> prices,
  Map<String, double> changes,
) {
  final key = sort.key;
  if (key == null) {
    return manual;
  }
  final direction = sort.descending ? -1 : 1;
  final values = key == SortKey.price ? prices : changes;
  final order = [for (var i = 0; i < manual.length; i++) i];
  order.sort((a, b) {
    final x = manual[a];
    final y = manual[b];
    final int compared;
    if (key == SortKey.name) {
      // The shown name: a listing key's symbol (018).
      final nx = (Listing.parse(x)?.symbol ?? x).toLowerCase();
      final ny = (Listing.parse(y)?.symbol ?? y).toLowerCase();
      compared = nx.compareTo(ny) * direction;
    } else {
      final vx = values[x];
      final vy = values[y];
      if (vx == null || vy == null) {
        // Missing values last, whatever the direction.
        compared = (vx == null ? 1 : 0) - (vy == null ? 1 : 0);
      } else {
        compared = vx.compareTo(vy) * direction;
      }
    }
    // Ties keep the manual order (List.sort is not stable).
    return compared != 0 ? compared : a.compareTo(b);
  });
  return [for (final i in order) manual[i]];
}
