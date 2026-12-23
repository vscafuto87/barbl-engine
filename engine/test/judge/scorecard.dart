/// Scheda a punti di un piano: 0-100 con un voto per area, per confrontare
/// piani e versioni e trovare i peggiori. Ogni difetto toglie i suoi punti
/// alla sua area; un errore azzera la sicurezza e tiene il totale sotto 50.
library;

import 'plan_judge.dart';

/// Peso di ogni area nel totale (somma 100): prima quello che decide il
/// risultato (volume, equilibrio), poi recupero e struttura della seduta.
const Map<Area, int> areaWeights = {
  Area.safety: 10,
  Area.volume: 30,
  Area.balance: 20,
  Area.recovery: 12,
  Area.structure: 12,
  Area.time: 8,
  Area.variety: 8,
};

/// Totale massimo di un piano con un errore.
const double errorCap = 49;

class Scorecard {
  Scorecard(this.areas, this.total);

  factory Scorecard.of(List<Finding> findings) {
    final areas = {for (final a in Area.values) a: 100.0};
    var error = false;
    for (final f in findings) {
      final c = criteria[f.criterion]!;
      error |= c.severity == Severity.error;
      areas[c.area] = (areas[c.area]! - f.cost).clamp(0, 100).toDouble();
    }
    var total = 0.0;
    for (final e in areaWeights.entries) {
      total += areas[e.key]! * e.value / 100;
    }
    return Scorecard(areas, error && total > errorCap ? errorCap : total);
  }

  final Map<Area, double> areas;
  final double total;

  @override
  String toString() =>
      '${total.toStringAsFixed(1).padLeft(5)}  '
      '${[for (final e in areas.entries) '${e.key.name} ${e.value.round()}'].join('  ')}';
}

/// Media, minimo e quinto percentile dei totali.
Map<String, double> scoreStats(Iterable<List<Finding>> judged) {
  final totals = [for (final f in judged) Scorecard.of(f).total]..sort();
  if (totals.isEmpty) return const {'mean': 0, 'p5': 0, 'min': 0};
  double round(double v) => (v * 10).roundToDouble() / 10;
  return {
    'mean': round(totals.reduce((a, b) => a + b) / totals.length),
    'p5': round(totals[totals.length ~/ 20]),
    'min': round(totals.first),
  };
}
