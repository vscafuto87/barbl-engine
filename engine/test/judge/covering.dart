/// Disegni di copertura: poche righe che toccano ogni combinazione di [t]
/// livelli di fattori diversi (a coppie, a terne). Deterministico.
library;

/// Riga: un indice di livello per fattore.
typedef Row = List<int>;

/// Generatore pseudo-casuale piccolo e uguale su ogni piattaforma
/// (xorshift a 32 bit): il fuzz con lo stesso seme dà gli stessi profili.
class Prng {
  Prng(int seed) : _s = (seed * 0x9e3779b1 + 0x7f4a7c15) & 0xffffffff {
    if (_s == 0) _s = 1;
  }
  int _s;

  int next(int max) {
    _s ^= (_s << 13) & 0xffffffff;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xffffffff;
    return _s % max;
  }

  bool chance(int percent) => next(100) < percent;
  T pick<T>(List<T> of) => of[next(of.length)];
}

/// Le righe che coprono ogni combinazione ammessa di [t] livelli.
/// [levels] è il numero di livelli per fattore, [allowed] dice se una
/// scelta parziale (null = non ancora scelto) può stare in una riga.
/// A ogni passo parte dalla prima combinazione scoperta e completa la riga
/// scegliendo, tra [tries] tentativi, quella che ne copre di più.
List<Row> coveringRows(
  List<int> levels,
  int t,
  bool Function(List<int?> partial) allowed, {
  int tries = 12,
  int seed = 1,
}) {
  final n = levels.length;
  final subsets = <List<int>>[];
  void combos(int from, List<int> chosen) {
    if (chosen.length == t) {
      subsets.add([...chosen]);
      return;
    }
    for (var i = from; i < n; i++) {
      combos(i + 1, [...chosen, i]);
    }
  }

  combos(0, []);
  int code(List<int> subset, List<int?> row) {
    var c = 0;
    for (final f in subset) {
      c = c * levels[f] + row[f]!;
    }
    return c;
  }

  // Combinazioni ancora scoperte per insieme di fattori.
  final open = <Set<int>>[];
  for (final s in subsets) {
    final set = <int>{};
    final partial = List<int?>.filled(n, null);
    void fill(int k) {
      if (k == s.length) {
        if (allowed(partial)) set.add(code(s, partial));
        return;
      }
      for (var v = 0; v < levels[s[k]]; v++) {
        partial[s[k]] = v;
        fill(k + 1);
      }
      partial[s[k]] = null;
    }

    fill(0);
    open.add(set);
  }

  final rng = Prng(seed);
  final rows = <Row>[];
  for (var si = 0; si < subsets.length; si++) {
    while (open[si].isNotEmpty) {
      // La prima combinazione scoperta di questo insieme.
      var c = open[si].first;
      final start = List<int?>.filled(n, null);
      for (final f in subsets[si].reversed) {
        start[f] = c % levels[f];
        c ~/= levels[f];
      }
      Row? best;
      var bestGain = -1;
      for (var k = 0; k < tries; k++) {
        final row = [...start];
        var ok = true;
        for (var f = 0; f < n && ok; f++) {
          if (row[f] != null) continue;
          final from = rng.next(levels[f]);
          ok = false;
          for (var d = 0; d < levels[f]; d++) {
            row[f] = (from + d) % levels[f];
            if (allowed(row)) {
              ok = true;
              break;
            }
          }
        }
        if (!ok) continue;
        var gain = 0;
        for (var i = si; i < subsets.length; i++) {
          if (open[i].contains(code(subsets[i], row))) gain++;
        }
        if (gain > bestGain) {
          bestGain = gain;
          best = [for (final v in row) v!];
        }
      }
      if (best == null) {
        // Nessuna riga può contenerla: non è una combinazione ammessa.
        open[si].remove(open[si].first);
        continue;
      }
      rows.add(best);
      for (var i = si; i < subsets.length; i++) {
        open[i].remove(code(subsets[i], best));
      }
    }
  }
  return rows;
}
