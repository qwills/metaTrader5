//+------------------------------------------------------------------+
//|                                                 ExeMyCalc.mq5    |
//|                                                     will_santoso |
//|                                                                  |
//+------------------------------------------------------------------+
#property copyright "will_santoso"
#property link      ""
#property version   "1.03"
#include "MMDialog.mqh"

input double risk_pct = 1.0; //Risk in %;

//--- initialize class
CMMDialog MMDialog(risk_pct);

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
//--- create application dialog
   if(!MMDialog.Create(0, "exeMyCalc", 0, 50, 125, 670, 525))
      return(INIT_FAILED);

//--- run application
   if(!MMDialog.Run() || !EventSetTimer(1))
      return(INIT_FAILED);
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   MMDialog.Destroy(reason);
}

//+------------------------------------------------------------------+
//| Timer refresh                                                   |
//+------------------------------------------------------------------+
void OnTimer()
{
   MMDialog.RefreshPreview();
}

//+------------------------------------------------------------------+
//| ChartEvent function                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int32_t id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   MMDialog.ChartEvent(id, lparam, dparam, sparam);
}
//+------------------------------------------------------------------+
