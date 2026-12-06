//+------------------------------------------------------------------+
//|                                                 MMCalculator.mqh  |
//+------------------------------------------------------------------+
#ifndef MM_CALCULATOR_MQH
#define MM_CALCULATOR_MQH

#include "MMTypes.mqh"

double MMReadNumber(string text, const bool empty_is_zero = false)
{
   StringTrimLeft(text);
   StringTrimRight(text);
   if(StringLen(text) == 0) return empty_is_zero ? 0.0 : EMPTY_VALUE;
   bool decimal = false, digit = false;
   for(int i = 0; i < StringLen(text); i++)
   {
      ushort c = StringGetCharacter(text, i);
      if(c >= '0' && c <= '9') { digit = true; continue; }
      if(c == '.' && !decimal) { decimal = true; continue; }
      return EMPTY_VALUE;
   }
   if(!digit) return EMPTY_VALUE;
   double value = StringToDouble(text);
   return MathIsValidNumber(value) ? value : EMPTY_VALUE;
}

bool MMValidRisk(const double risk)
{
   return MathIsValidNumber(risk) && risk > 0.0 && risk <= 100.0;
}

bool MMValidQuote(const MqlTick &tick)
{
   return tick.time > 0 && MathIsValidNumber(tick.bid) && MathIsValidNumber(tick.ask)
          && tick.bid > 0.0 && tick.ask >= tick.bid;
}

bool MMValidDistance(const double distance, const double minimum)
{
   return MathIsValidNumber(distance) && distance > 0.0
          && distance + _Point * 0.000001 >= minimum;
}

string MMPointsText(const double entry, const double price)
{
   if(entry <= 0.0 || price <= 0.0 || _Point <= 0.0) return "-";
   return DoubleToString(MathAbs(entry - price) / _Point, 0) + " pt";
}

int MMVolumeDigits(const double volume_step)
{
   int digits = 0;
   double value = volume_step;

   while(digits < 8 && MathAbs(value - MathRound(value)) > 0.00000001)
   {
      value *= 10.0;
      digits++;
   }

   return digits;
}

double MMNormalizeVolumeDown(const double volume)
{
   double volume_step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double volume_min = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double volume_max = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

   if(volume <= 0.0 || volume_step <= 0.0)
      return 0.0;

   double normalized = MathFloor(volume / volume_step) * volume_step;

   if(volume_max > 0.0 && normalized > volume_max)
      normalized = MathFloor(volume_max / volume_step) * volume_step;

   if(normalized < volume_min)
      return 0.0;

   return NormalizeDouble(normalized, MMVolumeDigits(volume_step));
}

double MMNormalizePrice(const double price)
{
   double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   if(!MathIsValidNumber(price) || price <= 0.0 || price == EMPTY_VALUE)
      return 0.0;

   if(tick_size > 0.0)
      return NormalizeDouble(MathRound(price / tick_size) * tick_size, Digits());

   return NormalizeDouble(price, Digits());
}

double MMNormalizePriceUp(const double price)
{
   double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   if(price <= 0.0)
      return 0.0;

   if(tick_size > 0.0)
      return NormalizeDouble(MathCeil((price - 0.0000000001) / tick_size) * tick_size, Digits());

   return NormalizeDouble(price, Digits());
}

double MMNormalizePriceDown(const double price)
{
   double tick_size = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   if(price <= 0.0)
      return 0.0;

   if(tick_size > 0.0)
      return NormalizeDouble(MathFloor((price + 0.0000000001) / tick_size) * tick_size, Digits());

   return NormalizeDouble(price, Digits());
}

double MMMinimumStopsDistance()
{
   int stops_level = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   int freeze_level = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL);
   int required_level = MathMax(stops_level, freeze_level);

   return (double)required_level * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
}

double MMRiskVolume(const ENUM_ORDER_TYPE side, const double entry, const double sl, const double risk_percent)
{
   double minimum = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double budget = AccountInfoDouble(ACCOUNT_BALANCE) * (risk_percent / 100.0);
   double profit = 0.0;
   if(budget <= 0.0 || minimum <= 0.0
      || !OrderCalcProfit(side, _Symbol, minimum, entry, sl, profit)
      || !MathIsValidNumber(profit) || profit >= 0.0)
      return EMPTY_VALUE;

   double raw = budget / (-profit) * minimum;
   if(!MathIsValidNumber(raw)) return EMPTY_VALUE;
   double volume = MMNormalizeVolumeDown(raw);
   if(volume <= 0.0) return 0.0;

   if(!OrderCalcProfit(side, _Symbol, volume, entry, sl, profit)
      || !MathIsValidNumber(profit) || profit >= 0.0 || -profit > budget)
      return EMPTY_VALUE;
   return volume;
}

string MMRewardRiskText(const double entry, const double sl, const double tp)
{
   if(tp <= 0.0)
      return "-";

   double risk = MathAbs(entry - sl);
   if(risk <= 0.0)
      return "-";

   bool is_buy = (sl < entry);
   if(is_buy && tp <= entry)
      return "-";
   if(!is_buy && tp >= entry)
      return "-";

   double reward = (is_buy ? tp - entry : entry - tp);
   if(reward <= 0.0)
      return "-";

   return DoubleToString(reward / risk, 2);
}

string MMRewardRiskText(const double entry, const double buy_sl, const double sell_sl, const double tp)
{
   if(tp > entry)
      return MMRewardRiskText(entry, buy_sl, tp);
   if(tp < entry)
      return MMRewardRiskText(entry, sell_sl, tp);

   return "-";
}

bool MMTPFromRewardRisk(const double entry, const double sl, const double rr, double &tp)
{
   double risk = MathAbs(entry - sl);
   if(!MathIsValidNumber(rr) || rr == EMPTY_VALUE || rr <= 0.0 || risk <= 0.0)
      return false;

   tp = entry + risk * rr;
   if(sl > entry)
      tp = entry - risk * rr;

   return true;
}

string MMLotText(const ENUM_ORDER_TYPE side, const double entry, const double sl, const double riskpct)
{
   double lot = MMRiskVolume(side, entry, sl, riskpct);
   if(lot == EMPTY_VALUE || lot <= 0.0)
      return "-";

   return DoubleToString(lot, MMVolumeDigits(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP)));
}

#endif
