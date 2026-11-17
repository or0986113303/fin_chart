import '../models/indicator_config.dart';

/// 簡單移動平均。回傳與 [values] 等長的串列，資料不足 [period] 筆的位置為 null。
List<double?> sma(List<double> values, int period) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', '必須大於 0');
  }
  final out = List<double?>.filled(values.length, null);
  var sum = 0.0;
  for (var i = 0; i < values.length; i++) {
    sum += values[i];
    if (i >= period) {
      sum -= values[i - period];
    }
    if (i >= period - 1) {
      out[i] = sum / period;
    }
  }
  return out;
}

/// 指數移動平均。以前 [period] 筆的 SMA 作為起始值，平滑係數 2 / (period + 1)。
List<double?> ema(List<double> values, int period) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', '必須大於 0');
  }
  final out = List<double?>.filled(values.length, null);
  if (values.length < period) {
    return out;
  }
  var seed = 0.0;
  for (var i = 0; i < period; i++) {
    seed += values[i];
  }
  var prev = seed / period;
  out[period - 1] = prev;
  final k = 2 / (period + 1);
  for (var i = period; i < values.length; i++) {
    prev = values[i] * k + prev * (1 - k);
    out[i] = prev;
  }
  return out;
}

/// 依設定計算對應的均線。
List<double?> movingAverage(List<double> values, IndicatorConfig config) {
  switch (config.type) {
    case MaType.sma:
      return sma(values, config.period);
    case MaType.ema:
      return ema(values, config.period);
  }
}
