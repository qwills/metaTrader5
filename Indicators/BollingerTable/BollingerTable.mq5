#property copyright "will_santoso"
#property version   "2.01"
#property description "Bollinger Bands with a current-candle multi-timeframe middle-band table."
#property indicator_chart_window
#property indicator_buffers 3
#property indicator_plots 3
#property indicator_label1 "Middle BB"
#property indicator_type1 DRAW_LINE
#property indicator_color1 clrDodgerBlue
#property indicator_label2 "Upper BB"
#property indicator_type2 DRAW_LINE
#property indicator_color2 clrRed
#property indicator_label3 "Lower BB"
#property indicator_type3 DRAW_LINE
#property indicator_color3 clrGreen

input int                InpPeriod       = 20;          // BB period
input double             InpDeviation    = 2.0;         // Standard deviations
input ENUM_APPLIED_PRICE InpAppliedPrice = PRICE_CLOSE; // BB applied price
input color              InpUpperColor   = clrRed;      // Upper BB line color
input color              InpMiddleColor  = clrDodgerBlue;// Middle BB line color
input color              InpLowerColor   = clrGreen;    // Lower BB line color
input int                InpTableX       = 20;          // Table left offset (pixels)
input int                InpTableY       = 125;         // Table top offset (pixels)
input int                InpFontSize     = 10;          // Table font size (8..16)
input bool               InpShowM1       = false;       // Show M1
input bool               InpShowM5       = false;       // Show M5
input bool               InpShowM15      = true;        // Show M15
input bool               InpShowM30      = true;        // Show M30
input bool               InpShowH1       = true;        // Show H1
input bool               InpShowH4       = true;        // Show H4
input bool               InpShowD1       = false;       // Show D1
input bool               InpShowW1       = false;       // Show W1
input bool               InpShowMN1      = false;       // Show MN1

#include "BollingerSignal.mqh"
#include "BollingerData.mqh"

CBollingerData Data;
double MiddleBuffer[], UpperBuffer[], LowerBuffer[];
double CopyMiddle[], CopyUpper[], CopyLower[];

#include "BollingerTableView.mqh"

int InitFailure(const string stage, const int result = INIT_FAILED)
{
   PrintFormat("BollingerTable: initialization failed at %s (error=%d)", stage, GetLastError());
   return result;
}

int OnInit()
{
   Data.Close();
   Prefix = "";
   TableNeedsRepair = false;
   LayoutCheckPending = false; LastRepairLog = 0;
   RestorePending = false; RestoreRetry = false; NextAuditTime = 0; ForgetQueuedDisplay();
   ArrayInitialize(LastValidTime, 0);
   ArrayInitialize(PublishedTime, 0);
   for(int i = 0; i < 9; i++) { LastValidText[i] = ""; RowFresh[i] = false; }
   ConfigureTimeframes();
   TableKey = TableSettingsKey();
   RestorePending = SelectedCount > 0;
   if(InpPeriod < 2 || InpPeriod >= 2147483647 || !MathIsValidNumber(InpDeviation) || InpDeviation <= 0 ||
      InpTableX < 0 || InpTableY < 0 || InpFontSize < 8 || InpFontSize > 16)
      return InitFailure("inputs", INIT_PARAMETERS_INCORRECT);
   if(!SetIndexBuffer(0, MiddleBuffer, INDICATOR_DATA) ||
      !SetIndexBuffer(1, UpperBuffer, INDICATOR_DATA) ||
      !SetIndexBuffer(2, LowerBuffer, INDICATOR_DATA)) return InitFailure("plot buffers");
   ArraySetAsSeries(MiddleBuffer, false); ArraySetAsSeries(UpperBuffer, false);
   ArraySetAsSeries(LowerBuffer, false);
   for(int i = 0; i < 3; i++)
      if(!PlotIndexSetInteger(i, PLOT_DRAW_BEGIN, InpPeriod - 1)) return InitFailure("plot draw begin");
   if(!PlotIndexSetInteger(0, PLOT_LINE_COLOR, InpMiddleColor) ||
      !PlotIndexSetInteger(1, PLOT_LINE_COLOR, InpUpperColor) ||
      !PlotIndexSetInteger(2, PLOT_LINE_COLOR, InpLowerColor)) return InitFailure("plot colors");
   if(!IndicatorSetInteger(INDICATOR_DIGITS, _Digits) ||
      !IndicatorSetString(INDICATOR_SHORTNAME, "BollingerTable (" + IntegerToString(InpPeriod) + ", " +
                         DoubleToString(InpDeviation, 2) + ")")) return InitFailure("indicator properties");
   if(!Data.Create(_Symbol, _Period, InpPeriod, InpDeviation, InpAppliedPrice))
      return InitFailure("iBands handle");
   if(SelectedCount > 0)
   {
      // No graphical API, history read or restoration in init.
      if(!EventSetTimer(1)) return InitFailure("timer");
   }
   PrintFormat("BollingerTable 2.01: initialized (%s, %s, %d table rows)",
               _Symbol, EnumToString(_Period), SelectedCount);
   return INIT_SUCCEEDED;
}

int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
{
   int previous = prev_calculated <= rates_total ? prev_calculated : 0;
   if(previous == 0)
   {
      ArrayInitialize(MiddleBuffer, EMPTY_VALUE); ArrayInitialize(UpperBuffer, EMPTY_VALUE);
      ArrayInitialize(LowerBuffer, EMPTY_VALUE);
   }
   else if(previous < rates_total)
   {
      ArrayFill(MiddleBuffer, previous, rates_total - previous, EMPTY_VALUE);
      ArrayFill(UpperBuffer, previous, rates_total - previous, EMPTY_VALUE);
      ArrayFill(LowerBuffer, previous, rates_total - previous, EMPTY_VALUE);
   }
   int handle = Data.ChartHandle();
   if(rates_total < InpPeriod || BarsCalculated(handle) < rates_total) return previous;
   int count = previous > 0 ? rates_total - previous + 1 : rates_total;
   if(CopyBuffer(handle, 0, 0, count, CopyMiddle) != count ||
      CopyBuffer(handle, 1, 0, count, CopyUpper) != count ||
      CopyBuffer(handle, 2, 0, count, CopyLower) != count) return previous;
   int start = rates_total - count;
   for(int i = 0; i < count; i++)
   {
      MiddleBuffer[start+i] = CopyMiddle[i]; UpperBuffer[start+i] = CopyUpper[i];
      LowerBuffer[start+i] = CopyLower[i];
   }
   return rates_total;
}

void OnTimer() { RefreshTable(); }

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(reason == REASON_CHARTCHANGE)
   {
      // No graphical calls, reads, deletion or redraw during a timeframe change.
      // The last periodic checkpoint is validated by the next instance's timer.
      if(Prefix != "" && !SetLease(Prefix, 1))
         PrintFormat("BollingerTable: could not release table checkpoint (error=%d)", GetLastError());
   }
   else
   {
      // Removal/init failure before the first timer still owns one released table.
      if(Prefix == "" && RestorePending) RestoreTable();
      if(Prefix != "") DeleteTable(Prefix);
   }
   Data.Close();
}
