#ifndef BOLLINGER_TABLE_SIGNAL_MQH
#define BOLLINGER_TABLE_SIGNAL_MQH

enum ENUM_BB_SIGNAL
{
   BB_EQUAL,
   BB_ABOVE,
   BB_BELOW,
   BB_GOLDEN_CROSS,
   BB_DEAD_CROSS
};

int BollingerSide(const double close, const double middle)
{
   double close_abs = close < 0 ? -close : close;
   double middle_abs = middle < 0 ? -middle : middle;
   double scale = close_abs > middle_abs ? close_abs : middle_abs;
   // Treat machine-level native MA rounding as equality; do not round to digits.
   double tolerance = 8.0 * 2.2204460492503131e-16 * scale;
   double difference = close - middle;
   if(difference > tolerance) return 1;
   if(difference < -tolerance) return -1;
   return 0;
}

// Compare the previous closed bar and the current bar with their own middle bands.
ENUM_BB_SIGNAL BollingerSignal(const double previous_close,
                              const double previous_middle,
                              const double latest_close,
                              const double latest_middle)
{
   int previous_side = BollingerSide(previous_close, previous_middle);
   int latest_side = BollingerSide(latest_close, latest_middle);
   if(latest_side > 0)
      return previous_side <= 0 ? BB_GOLDEN_CROSS : BB_ABOVE;
   if(latest_side < 0)
      return previous_side >= 0 ? BB_DEAD_CROSS : BB_BELOW;
   return BB_EQUAL;
}

#endif
