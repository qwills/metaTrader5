//+------------------------------------------------------------------+
//|                                                     MMDialog.mqh |
//|                                                     will_santoso |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "will_santoso"
#property link      "https://www.mql5.com"
#property version   "1.04"

#include <Controls\Dialog.mqh>
#include <Controls\Button.mqh>
#include <Controls\Edit.mqh>
#include <Controls\Label.mqh>
#include <Controls\Panel.mqh>
#include <Trade/Trade.mqh>
#include "MMConfig.mqh"
#include "MMNames.mqh"
#include "MMCalculator.mqh"
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
class CMMDialog : public CAppDialog
{
private:
   CTrade m_ct;
   double m_inpRiskPct;
   bool m_preview_changed;
   double m_defRiskPct;

   // Decorative frames are registered before the interactive controls.
   CPanel m_BuyFrame[5], m_SellFrame[5];
   CLabel m_BuyGroupTitle, m_SellGroupTitle;
   CLabel m_BuySLPoints, m_BuyTPPoints, m_SellSLPoints, m_SellTPPoints;
   CLabel m_BuyLiveRR, m_SellLiveRR, m_OrderStatus;

   //Button
   CButton m_buyButton;
   CButton m_sellButton;
   CButton m_resetButton;
   //Label
   CLabel m_RiskLabel;
   CLabel m_RiskUSDLabel;
   CLabel m_BuySLLabel;
   CLabel m_BuyTPLabel;
   CLabel m_BuyRRLabel;
   CLabel m_BuyLotLabel;
   CLabel m_BuyLotValueLabel;
   CLabel m_SellSLLabel;
   CLabel m_SellTPLabel;
   CLabel m_SellRRLabel;
   CLabel m_SellLotLabel;
   CLabel m_SellLotValueLabel;
   //Edit
   CEdit m_RiskEdit;
   CEdit m_BuySLEdit;
   CEdit m_BuyTPEdit;
   CEdit m_BuyRREdit;
   CEdit m_SellSLEdit;
   CEdit m_SellTPEdit;
   CEdit m_SellRREdit;

public:
   CMMDialog();
   CMMDialog(const double &inpRiskPct);
   ~CMMDialog();

   //--- create
   virtual bool Create(const long chart,
                       const string name,
                       const int subwin,
                       const int x1,
                       const int y1,
                       const int x2,
                       const int y2);
   //--- chart event handler
   virtual bool OnEvent(const int id, const long &lparam, const double &dparam, const string &sparam);

   void RefreshPreview();

protected:
   bool CreateGroup(CPanel &frame[], const long chart, const string name, const int subwin,
                    const int left, const int top, const int width, const int bottom);
   bool CreateGroupEdge(CPanel &edge, const long chart, const string name, const int subwin,
                        const int x1, const int y1, const int x2, const int y2);
   bool CreateInputRow(CLabel &label, CEdit &edit, const long chart, const string name,
                       const int subwin, const string caption, const string value,
                       const int left, const int top, const int width, CLabel &detail);
   bool              CreateButton(CButton &cbutt,
                                  const long chart,
                                  const string name,
                                  const int subwin,
                                  const string text,
                                  const int x1,
                                  const int y1,
                                  const int x2,
                                  const int y2);
   bool              CreateEdit(CEdit &cedit,
                                const long chart,
                                const string name,
                                const int subwin,
                                const string text,
                                const int x1,
                                const int y1,
                                const int x2,
                                const int y2,
                                bool readonly,
                                ENUM_ALIGN_MODE txtAlign = ALIGN_CENTER);
   bool              CreateLabel(CLabel &clabel,
                                 const long chart,
                                 const string name,
                                 const int subwin,
                                 const string text,
                                 const int x1,
                                 const int y1,
                                 const int x2,
                                 const int y2);

   MMInputs ReadInputs();
   bool SyncEditFromLine(const string line_name);
   bool SyncLineFromEdit(const string edit_name);
   bool UpdateInfoLabels();
   bool UpdatePreview(const bool sync_rr);
   bool UpdateSidePreview(const MMInputs &inputs, const double entry, const double exit_quote,
                          const double minimum, const bool buy, const bool sync_rr);
   bool SetDisplayText(const string name, const string text);
   bool ApplyRRToTP(const bool buy);
   bool ResetPanel();
   double DefaultBuySL(const double entry);
   double DefaultSellSL(const double entry);
   string OrderComment(const MMInputs &inputs,
                       const double entry,
                       const double sl,
                       const double tp);
   bool PrepareMarketOrder(const MMInputs &inputs,
                           const ENUM_ORDER_TYPE requested_type,
                           double &entry,
                           double &sl,
                           double &tp,
                           string &error_message);
   bool PlaceMarketOrder(const MMInputs &inputs, const ENUM_ORDER_TYPE order_type);
};

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CMMDialog::CMMDialog()
{
   m_defRiskPct = 0.0;
   m_inpRiskPct = 0.0;
   m_preview_changed = false;
}

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CMMDialog::CMMDialog(const double &inpRiskPct)
{
//--- set user input
   m_defRiskPct = inpRiskPct;
   m_inpRiskPct = m_defRiskPct;
   m_preview_changed = false;
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
CMMDialog::~CMMDialog()
{
   ObjectsDeleteAll(0, MM_OBJECT_PREFIX);
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::Create(const long chart, const string name, const int subwin, const int x1, const int y1, const int x2, const int y2)
{
   // Leave room for the native dialog border/client insets.
   int clientRight = x2 - x1 - INDENT_LEFT - INDENT_RIGHT;
   int groupLeft = 6, groupGap = 16;
   int groupWidth = (clientRight - groupLeft - groupGap) / 2;
   int buyX = groupLeft, sellX = buyX + groupWidth + groupGap;
   int groupTop = 62, groupBottom = 278;
   int resetX = (clientRight + groupLeft - BUTTON_WIDTH) / 2;

   if(!CAppDialog::Create(chart, name, subwin, x1, y1, x2, y2) || !Caption("ExeMyCalc"))
      return false;

   // Lines and their existing names/defaults stay connected to the same inputs.
   double ask = MMNormalizePrice(SymbolInfoDouble(_Symbol, SYMBOL_ASK));
   double bid = MMNormalizePrice(SymbolInfoDouble(_Symbol, SYMBOL_BID));
   HLineCreate(0, "BuySL", DefaultBuySL(bid), clrOrangeRed);
   HLineCreate(0, "BuyTP", 0.0, clrGreen);
   HLineCreate(0, "SellSL", DefaultSellSL(ask), clrTomato);
   HLineCreate(0, "SellTP", 0.0, clrSeaGreen);

   if(!CreateGroup(m_BuyFrame, chart, "BuyGroup", subwin, buyX, groupTop, groupWidth, groupBottom)
      || !CreateGroup(m_SellFrame, chart, "SellGroup", subwin, sellX, groupTop, groupWidth, groupBottom)
      || !CreateLabel(m_BuyGroupTitle, chart, "BuyGroupTitle", subwin, "BUY", buyX + 14, 52, buyX + 76, 72)
      || !CreateLabel(m_SellGroupTitle, chart, "SellGroupTitle", subwin, "SELL", sellX + 14, 52, sellX + 76, 72))
      return false;

   // Center the complete Risk-label/edit/amount row over the two groups.
   int riskLabelWidth = 64, riskEditWidth = 116, riskAmountWidth = 148;
   int riskEditGap = 12, riskAmountGap = 20;
   int riskRowWidth = riskLabelWidth + riskEditGap + riskEditWidth + riskAmountGap + riskAmountWidth;
   int riskX = (groupLeft + clientRight - riskRowWidth) / 2;
   int riskEditX = riskX + riskLabelWidth + riskEditGap;
   int riskAmountX = riskEditX + riskEditWidth + riskAmountGap;
   if(!CreateLabel(m_RiskLabel, chart, "Risk", subwin, "Risk %", riskX, 16, riskX + riskLabelWidth, 40)
      || !CreateEdit(m_RiskEdit, chart, "Risk", subwin, DoubleToString(m_inpRiskPct, 2), riskEditX, 12, riskEditX + riskEditWidth, 40, false)
      || !CreateLabel(m_RiskUSDLabel, chart, "RiskUSD", subwin, "-", riskAmountX, 16, riskAmountX + riskAmountWidth, 40))
      return false;

   if(!CreateInputRow(m_BuySLLabel, m_BuySLEdit, chart, "BuySL", subwin, "SL", DoubleToString(DefaultBuySL(bid), Digits()), buyX, 84, groupWidth, m_BuySLPoints)
      || !CreateInputRow(m_BuyTPLabel, m_BuyTPEdit, chart, "BuyTP", subwin, "TP", "0.0", buyX, 120, groupWidth, m_BuyTPPoints)
      || !CreateInputRow(m_BuyRRLabel, m_BuyRREdit, chart, "BuyRR", subwin, "RR", "0.0", buyX, 156, groupWidth, m_BuyLiveRR)
      || !CreateLabel(m_BuyLotLabel, chart, "BuyLot", subwin, "LOT", buyX + 14, 196, buyX + 64, 220)
      || !CreateLabel(m_BuyLotValueLabel, chart, "BuyLotValue", subwin, "-", buyX + 70, 196, buyX + groupWidth - 14, 220)
      || !CreateButton(m_buyButton, chart, "buy", subwin, "BUY", buyX + 14, 232, buyX + groupWidth - 14, 264))
      return false;

   if(!CreateInputRow(m_SellSLLabel, m_SellSLEdit, chart, "SellSL", subwin, "SL", DoubleToString(DefaultSellSL(ask), Digits()), sellX, 84, groupWidth, m_SellSLPoints)
      || !CreateInputRow(m_SellTPLabel, m_SellTPEdit, chart, "SellTP", subwin, "TP", "0.0", sellX, 120, groupWidth, m_SellTPPoints)
      || !CreateInputRow(m_SellRRLabel, m_SellRREdit, chart, "SellRR", subwin, "RR", "0.0", sellX, 156, groupWidth, m_SellLiveRR)
      || !CreateLabel(m_SellLotLabel, chart, "SellLot", subwin, "LOT", sellX + 14, 196, sellX + 64, 220)
      || !CreateLabel(m_SellLotValueLabel, chart, "SellLotValue", subwin, "-", sellX + 70, 196, sellX + groupWidth - 14, 220)
      || !CreateButton(m_sellButton, chart, "sell", subwin, "SELL", sellX + 14, 232, sellX + groupWidth - 14, 264)
      || !CreateButton(m_resetButton, chart, "reset", subwin, "RESET", resetX, 296, resetX + BUTTON_WIDTH, 328)
      || !CreateLabel(m_OrderStatus, chart, "OrderStatus", subwin, "", 14, 334, clientRight - 14, 356))
      return false;

   return UpdateInfoLabels();
}

// Thin edges leave an actual gap for the transparent title: no filled backdrop.
bool CMMDialog::CreateGroup(CPanel &frame[], const long chart, const string name, const int subwin,
                            const int left, const int top, const int width, const int bottom)
{
   int right = left + width;
   return CreateGroupEdge(frame[0], chart, name + ".TopLeft", subwin, left, top, left + 8, top + 1)
          && CreateGroupEdge(frame[1], chart, name + ".TopRight", subwin, left + 82, top, right, top + 1)
          && CreateGroupEdge(frame[2], chart, name + ".Left", subwin, left, top, left + 1, bottom)
          && CreateGroupEdge(frame[3], chart, name + ".Right", subwin, right - 1, top, right, bottom)
          && CreateGroupEdge(frame[4], chart, name + ".Bottom", subwin, left, bottom - 1, right, bottom);
}
bool CMMDialog::CreateGroupEdge(CPanel &edge, const long chart, const string name, const int subwin,
                                const int x1, const int y1, const int x2, const int y2)
{
   return edge.Create(chart, MMObjectName(name, "Panel"), subwin, x1, y1, x2, y2)
          && edge.BorderType(BORDER_FLAT) && edge.ColorBackground(clrSilver)
          && edge.ColorBorder(clrSilver) && Add(edge);
}
bool CMMDialog::CreateInputRow(CLabel &label, CEdit &edit, const long chart, const string name,
                               const int subwin, const string caption, const string value,
                               const int left, const int top, const int width, CLabel &detail)
{
   int detail_x = left + width - 98;
   return CreateLabel(label, chart, name, subwin, caption, left + 14, top + 4, left + 64, top + 28)
          && CreateEdit(edit, chart, name, subwin, value, left + 70, top, detail_x - 8, top + 28, false)
          && CreateLabel(detail, chart, name + "Detail", subwin, "-", detail_x, top + 4, left + width - 14, top + 28);
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::OnEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id == CHARTEVENT_OBJECT_DRAG
      && (sparam == MMLineName("BuySL") || sparam == MMLineName("BuyTP")
          || sparam == MMLineName("SellSL") || sparam == MMLineName("SellTP")))
      return SyncEditFromLine(sparam) && UpdateInfoLabels();

   if(id == CHARTEVENT_OBJECT_ENDEDIT)
   {
      if(sparam == MMEditName("Risk")) return UpdatePreview(false);
      if(sparam == MMEditName("BuyRR")) return ApplyRRToTP(true) && UpdatePreview(false);
      if(sparam == MMEditName("SellRR")) return ApplyRRToTP(false) && UpdatePreview(false);
      if(sparam == MMEditName("BuySL") || sparam == MMEditName("BuyTP")
         || sparam == MMEditName("SellSL") || sparam == MMEditName("SellTP"))
         return SyncLineFromEdit(sparam) && UpdateInfoLabels();
   }
   if(id == ON_CLICK + CHARTEVENT_CUSTOM && StringFind(sparam, ".Button") != -1)
   {
      if(sparam == MMButtonName("buy"))
      {
         MMInputs inputs = ReadInputs();
         if(!PlaceMarketOrder(inputs, ORDER_TYPE_BUY))
            return false;
      }
      else if(sparam == MMButtonName("sell"))
      {
         MMInputs inputs = ReadInputs();
         if(!PlaceMarketOrder(inputs, ORDER_TYPE_SELL))
            return false;
      }
      else if(sparam == MMButtonName("reset"))
      {
         if(!ResetPanel())
            return false;
      }
      return true;
   }
   return CAppDialog::OnEvent(id, lparam, dparam, sparam);
}

//+------------------------------------------------------------------+
//| Create buttons                                                   |
//+------------------------------------------------------------------+
bool CMMDialog::CreateButton(CButton &cbutt,
                             const long chart,
                             const string name,
                             const int subwin,
                             const string text,
                             const int x1,
                             const int y1,
                             const int x2,
                             const int y2)
{
   if(!cbutt.Create(chart, MMButtonName(name), subwin, x1, y1, x2, y2))
      return false;
   if(!cbutt.Text(text))
      return false;
   if(!Add(cbutt))
      return false;
   return true;
}

//+------------------------------------------------------------------+
//| Create edits                                                     |
//+------------------------------------------------------------------+
bool CMMDialog::CreateEdit(CEdit &cedit,
                           const long chart,
                           const string name,
                           const int subwin,
                           const string text,
                           const int x1,
                           const int y1,
                           const int x2,
                           const int y2,
                           bool readonly,
                           ENUM_ALIGN_MODE txtAlign)
{
   if(!cedit.Create(chart, MMEditName(name), subwin, x1, y1, x2, y2))
      return(false);
   if(!cedit.ReadOnly(readonly))
      return(false);
   if(!cedit.TextAlign(txtAlign))
      return(false);
   if(!cedit.Text(text))
      return(false);
   if(!Add(cedit))
      return(false);
   return true;
}

//+------------------------------------------------------------------+
//| Create labels                                                    |
//+------------------------------------------------------------------+
bool CMMDialog::CreateLabel(CLabel &clabel,
                            const long chart,
                            const string name,
                            const int subwin,
                            const string text,
                            const int x1,
                            const int y1,
                            const int x2,
                            const int y2)
{
   if(!clabel.Create(chart, MMLabelName(name), subwin, x1, y1, x2, y2))
      return(false);
   if(!clabel.Text(text))
      return(false);
   if(!Add(clabel))
      return(false);
   return true;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
MMInputs CMMDialog::ReadInputs()
{
   MMInputs inputs;
   inputs.risk_pct = MMReadNumber(ObjectGetString(0, MMEditName("Risk"), OBJPROP_TEXT));
   inputs.buy_sl = MMReadNumber(ObjectGetString(0, MMEditName("BuySL"), OBJPROP_TEXT));
   inputs.buy_tp = MMReadNumber(ObjectGetString(0, MMEditName("BuyTP"), OBJPROP_TEXT), true);
   inputs.buy_rr = MMReadNumber(ObjectGetString(0, MMEditName("BuyRR"), OBJPROP_TEXT));
   inputs.sell_sl = MMReadNumber(ObjectGetString(0, MMEditName("SellSL"), OBJPROP_TEXT));
   inputs.sell_tp = MMReadNumber(ObjectGetString(0, MMEditName("SellTP"), OBJPROP_TEXT), true);
   inputs.sell_rr = MMReadNumber(ObjectGetString(0, MMEditName("SellRR"), OBJPROP_TEXT));
   return inputs;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::SyncEditFromLine(const string line_name)
{
   string edit_name = line_name;
   StringReplace(edit_name, ".Line", ".Edit");

   ResetLastError();
   if(!ObjectSetString(0, edit_name, OBJPROP_TEXT, DoubleToString(ObjectGetDouble(0, line_name, OBJPROP_PRICE), Digits())))
   {
      Print(__FUNCTION__,
            ": failed to change the text! Error code = ", GetLastError());
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::SyncLineFromEdit(const string edit_name)
{
   string line_name = edit_name;
   StringReplace(line_name, ".Edit", ".Line");

   bool is_tp = edit_name == MMEditName("BuyTP") || edit_name == MMEditName("SellTP");
   double price = MMReadNumber(ObjectGetString(0, edit_name, OBJPROP_TEXT), is_tp);
   if(price == EMPTY_VALUE || (!is_tp && price <= 0.0)) return true;
   ResetLastError();
   if(!ObjectSetDouble(0, line_name, OBJPROP_PRICE, price))
   {
      Print(__FUNCTION__,
            ": failed to change the text! Error code = ", GetLastError());
      return false;
   }

   return true;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::SetDisplayText(const string name, const string text)
{
   if(ObjectGetString(0, name, OBJPROP_TEXT) == text) return true;
   if(!ObjectSetString(0, name, OBJPROP_TEXT, text)) return false;
   m_preview_changed = true;
   return true;
}

void CMMDialog::RefreshPreview()
{
   if(m_minimized) return;
   m_preview_changed = false;
   UpdatePreview(false);
   if(m_preview_changed) ChartRedraw();
}

bool CMMDialog::UpdateInfoLabels()
{
   return UpdatePreview(true);
}

bool CMMDialog::UpdatePreview(const bool sync_rr)
{
   MMInputs inputs = ReadInputs();
   MqlTick tick = {};
   bool have_quote = SymbolInfoTick(_Symbol, tick) && MMValidQuote(tick);
   double ask = have_quote ? MMNormalizePrice(tick.ask) : 0.0;
   double bid = have_quote ? MMNormalizePrice(tick.bid) : 0.0;
   double minimum = MMMinimumStopsDistance();
   bool buy_ok = UpdateSidePreview(inputs, ask, bid, minimum, true, sync_rr);
   bool sell_ok = UpdateSidePreview(inputs, bid, ask, minimum, false, sync_rr);
   string amount = MMValidRisk(inputs.risk_pct)
                   ? DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE) * (inputs.risk_pct / 100.0), 2)
                     + " " + AccountInfoString(ACCOUNT_CURRENCY)
                   : "-";
   return SetDisplayText(MMLabelName("RiskUSD"), amount) && buy_ok && sell_ok;
}

bool CMMDialog::UpdateSidePreview(const MMInputs &inputs, const double entry, const double exit_quote,
                                  const double minimum, const bool buy, const bool sync_rr)
{
   string side = buy ? "Buy" : "Sell";
   double sl = MMNormalizePrice(buy ? inputs.buy_sl : inputs.sell_sl);
   double tp = MMNormalizePrice(buy ? inputs.buy_tp : inputs.sell_tp);
   double stop_distance = buy ? exit_quote - sl : sl - exit_quote;
   double tp_distance = buy ? tp - exit_quote : exit_quote - tp;
   bool valid_sl = entry > 0.0 && sl > 0.0 && MMValidDistance(stop_distance, minimum);
   bool valid_tp = entry > 0.0 && tp > 0.0 && (buy ? tp > entry : tp < entry)
                   && MMValidDistance(tp_distance, minimum);
   string lot = valid_sl && MMValidRisk(inputs.risk_pct) ? MMLotText(buy ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, entry, sl, inputs.risk_pct) : "-";
   string rr = valid_sl && valid_tp ? MMRewardRiskText(entry, sl, tp) : "-";
   bool ok = SetDisplayText(MMLabelName(side + "SLDetail"), MMPointsText(entry, sl))
             && SetDisplayText(MMLabelName(side + "TPDetail"), MMPointsText(entry, tp))
             && SetDisplayText(MMLabelName(side + "RRDetail"), rr == "-" ? rr : "Live " + rr)
             && SetDisplayText(MMLabelName(side + "LotValue"), lot);
   if(sync_rr)
      ok = SetDisplayText(MMEditName(side + "RR"), rr == "-" ? "0.0" : rr) && ok;
   return ok;
}

bool CMMDialog::ApplyRRToTP(const bool buy)
{
   MMInputs inputs = ReadInputs();
   string side = buy ? "Buy" : "Sell";
   double rr = buy ? inputs.buy_rr : inputs.sell_rr;
   double sl = MMNormalizePrice(buy ? inputs.buy_sl : inputs.sell_sl);
   double old_tp = MMNormalizePrice(buy ? inputs.buy_tp : inputs.sell_tp);
   MqlTick tick = {};
   bool have_quote = SymbolInfoTick(_Symbol, tick) && MMValidQuote(tick);
   double entry = have_quote ? MMNormalizePrice(buy ? tick.ask : tick.bid) : 0.0;
   double exit_quote = have_quote ? MMNormalizePrice(buy ? tick.bid : tick.ask) : 0.0;
   double minimum = MMMinimumStopsDistance();
   double tp = 0.0;
   string error = "";
   if(rr == EMPTY_VALUE)
      error = "Enter a nonnegative RR. Use zero to remove TP.";
   else if(rr > 0.0)
   {
      if(!have_quote || sl <= 0.0 || !MMValidDistance(buy ? exit_quote - sl : sl - exit_quote, minimum)
         || !MMTPFromRewardRisk(entry, sl, rr, tp))
         error = "RR needs a current quote and a valid SL.";
      else
      {
         tp = MMNormalizePrice(tp);
         if(tp <= 0.0 || (buy ? tp <= entry : tp >= entry)
            || !MMValidDistance(buy ? tp - exit_quote : exit_quote - tp, minimum))
            error = "RR produces a TP that is invalid or too close to the market.";
      }
   }

   if(error != "")
   {
      string active_rr = entry > 0.0 && sl > 0.0 && (buy ? sl < entry : sl > entry)
                         ? MMRewardRiskText(entry, sl, old_tp) : "-";
      Alert(error);
      return SetDisplayText(MMEditName(side + "RR"), active_rr == "-" && old_tp <= 0.0 ? "0.0" : active_rr);
   }

   string tp_line = MMLineName(side + "TP");
   if(!ObjectSetDouble(0, tp_line, OBJPROP_PRICE, tp))
   {
      Alert("Cannot update the TP line.");
      return SetDisplayText(MMEditName(side + "RR"), "-");
   }
   if(!SetDisplayText(MMEditName(side + "TP"), DoubleToString(tp, Digits())))
   {
      ObjectSetDouble(0, tp_line, OBJPROP_PRICE, old_tp);
      Alert("Cannot update the TP input.");
      return SetDisplayText(MMEditName(side + "RR"), "-");
   }
   return true;
}

//+------------------------------------------------------------------+
bool CMMDialog::ResetPanel()
{
   double ask = MMNormalizePrice(SymbolInfoDouble(_Symbol, SYMBOL_ASK));
   double bid = MMNormalizePrice(SymbolInfoDouble(_Symbol, SYMBOL_BID));
   double buy_sl = DefaultBuySL(bid);
   double sell_sl = DefaultSellSL(ask);

   m_inpRiskPct = m_defRiskPct;

   ResetLastError();
   if(!ObjectSetString(0, MMEditName("Risk"), OBJPROP_TEXT, DoubleToString(m_defRiskPct, 2)))
   {
      Print(__FUNCTION__,
            ": failed to change the text! Error code = ", GetLastError());
      return false;
   }

   string edit_name[] = {"BuySL", "BuyTP", "BuyRR", "SellSL", "SellTP", "SellRR"};
   string edit_value[] = {
      DoubleToString(buy_sl, Digits()),
      "0.0",
      "0.0",
      DoubleToString(sell_sl, Digits()),
      "0.0",
      "0.0"
   };

   for(int i = 0; i < ArraySize(edit_name); i++)
   {
      ResetLastError();
      if(!ObjectSetString(0, MMEditName(edit_name[i]), OBJPROP_TEXT, edit_value[i]))
      {
         Print(__FUNCTION__,
               ": failed to change the text! Error code = ", GetLastError());
         return false;
      }
   }

   string line_name[] = {"BuySL", "BuyTP", "SellSL", "SellTP"};
   double line_value[] = {buy_sl, 0.0, sell_sl, 0.0};

   for(int i = 0; i < ArraySize(line_name); i++)
   {
      ResetLastError();
      if(!ObjectSetDouble(0, MMLineName(line_name[i]), OBJPROP_PRICE, line_value[i]))
      {
         Print(__FUNCTION__,
               ": failed to change the text! Error code = ", GetLastError());
         return false;
      }
   }

   return UpdateInfoLabels();
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
double CMMDialog::DefaultBuySL(const double entry)
{
   double distance = MMMinimumStopsDistance();
   if(distance <= 0.0) distance = MathMax(_Point, SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE));

   return MMNormalizePriceDown(entry - distance);
}

double CMMDialog::DefaultSellSL(const double entry)
{
   double distance = MMMinimumStopsDistance();
   if(distance <= 0.0) distance = MathMax(_Point, SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE));

   return MMNormalizePriceUp(entry + distance);
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
string CMMDialog::OrderComment(const MMInputs &inputs,
                               const double entry,
                               const double sl,
                               const double tp)
{
   return StringFormat("B:%.2f, R:%.2f %%, RR:%s",
                       AccountInfoDouble(ACCOUNT_BALANCE),
                       inputs.risk_pct,
                       MMRewardRiskText(entry, sl, tp));
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::PrepareMarketOrder(const MMInputs &inputs,
                                   const ENUM_ORDER_TYPE requested_type,
                                   double &entry,
                                   double &sl,
                                   double &tp,
                                   string &error_message)
{
   MqlTick tick = {};
   if(!SymbolInfoTick(_Symbol, tick) || !MMValidQuote(tick))
   {
      error_message = "Cannot read current Bid/Ask for " + _Symbol;
      return false;
   }

   double bid = MMNormalizePrice(tick.bid);
   double ask = MMNormalizePrice(tick.ask);
   sl = MMNormalizePrice(requested_type == ORDER_TYPE_BUY ? inputs.buy_sl : inputs.sell_sl);
   tp = (requested_type == ORDER_TYPE_BUY ? inputs.buy_tp : inputs.sell_tp);
   if(!MathIsValidNumber(tp) || tp == EMPTY_VALUE || tp < 0.0
      || (tp > 0.0 && MMNormalizePrice(tp) <= 0.0))
   {
      error_message = "TP must be a valid price or zero.";
      return false;
   }
   tp = MMNormalizePrice(tp);

   if(sl <= 0.0)
   {
      error_message = "SL must be a valid price.";
      return false;
   }

   if(requested_type == ORDER_TYPE_BUY)
   {
      entry = ask;
   }
   else if(requested_type == ORDER_TYPE_SELL)
   {
      entry = bid;
   }
   else
   {
      error_message = "Unsupported market order type.";
      return false;
   }

   double min_distance = MMMinimumStopsDistance();

   if(requested_type == ORDER_TYPE_BUY)
   {
      if(sl >= entry)
      {
         error_message = "BUY MARKET needs SL below Entry.";
         return false;
      }
      if(tp > 0.0 && tp <= entry)
      {
         error_message = "BUY MARKET needs TP above Entry.";
         return false;
      }
      if(!MMValidDistance(bid - sl, min_distance))
      {
         error_message = "BUY MARKET SL is too close to current Bid for this symbol.";
         return false;
      }
      if(tp > 0.0 && !MMValidDistance(tp - bid, min_distance))
      {
         error_message = "BUY MARKET TP is too close to current Bid for this symbol.";
         return false;
      }
   }
   else
   {
      if(sl <= entry)
      {
         error_message = "SELL MARKET needs SL above Entry.";
         return false;
      }
      if(tp > 0.0 && tp >= entry)
      {
         error_message = "SELL MARKET needs TP below Entry.";
         return false;
      }
      if(!MMValidDistance(sl - ask, min_distance))
      {
         error_message = "SELL MARKET SL is too close to current Ask for this symbol.";
         return false;
      }
      if(tp > 0.0 && !MMValidDistance(ask - tp, min_distance))
      {
         error_message = "SELL MARKET TP is too close to current Ask for this symbol.";
         return false;
      }
   }

   return true;
}

//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
bool CMMDialog::PlaceMarketOrder(const MMInputs &inputs, const ENUM_ORDER_TYPE order_type)
{
   SetDisplayText(MMLabelName("OrderStatus"), "");
   if(!MMValidRisk(inputs.risk_pct))
   {
      Alert("Risk must be above 0 and at most 100%.");
      return true;
   }
   double entry = 0.0;
   double sl = 0.0;
   double tp = 0.0;
   string validation_error = "";

   if(!PrepareMarketOrder(inputs, order_type, entry, sl, tp, validation_error))
   {
      Alert(validation_error);
      return true;
   }

   if(AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING
      && PositionSelect(_Symbol))
   {
      Alert("This netting account already has a position on " + _Symbol);
      return true;
   }

   double lot_val = MMRiskVolume(order_type, entry, sl, inputs.risk_pct);
   if(lot_val == EMPTY_VALUE)
   {
      Alert("Cannot calculate a valid stop-loss estimate in the account currency.");
      return true;
   }
   string comment = OrderComment(inputs, entry, sl, tp);
   printf("calculated lot: %g", lot_val);

   if(!MathIsValidNumber(lot_val) || lot_val <= 0.0 || lot_val < SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN))
   {
      Alert("LOT is not enough");
      return true;
   }

   if(!m_ct.SetTypeFillingBySymbol(_Symbol))
   {
      long execution = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_EXEMODE);
      if(execution == SYMBOL_TRADE_EXECUTION_MARKET)
      {
         Alert("Cannot determine a supported filling policy for " + _Symbol);
         return true;
      }
      m_ct.SetTypeFilling(ORDER_FILLING_RETURN);
   }

   ResetLastError();
   bool buy = order_type == ORDER_TYPE_BUY;
   bool sent = buy ? m_ct.Buy(lot_val, _Symbol, entry, sl, tp, comment)
                   : m_ct.Sell(lot_val, _Symbol, entry, sl, tp, comment);
   int local_error = GetLastError();
   uint retcode = m_ct.ResultRetcode();
   string side = buy ? "BUY" : "SELL";
   string result = side + (sent ? ": " : " request failed: ") + m_ct.ResultRetcodeDescription() + " (" + IntegerToString((long)retcode) + ")";
   SetDisplayText(MMLabelName("OrderStatus"), result);
   ChartRedraw();
   Print(result, ", deal=", m_ct.ResultDeal(), ", order=", m_ct.ResultOrder(), ", error=", local_error);
   if(!sent || (retcode != TRADE_RETCODE_DONE && retcode != TRADE_RETCODE_DONE_PARTIAL
                && retcode != TRADE_RETCODE_PLACED))
      Alert(result);
   return true;
}

bool HLineCreate(const long            chart_ID = 0,      // chart's ID
                 const string          name = "HLine",    // line name
                 double                price = 0,         // line price
                 const color           clr = clrRed,      // line color
                 const ENUM_LINE_STYLE style = STYLE_SOLID, // line style
                 const int             width = 1,         // line width
                 const bool            selection = true,  // highlight to move
                 const long            z_order = 0)       // priority for mouse click
{
   string OBJNAME = MMLineName(name);

   ResetLastError();
   if(!ObjectCreate(chart_ID, OBJNAME, OBJ_HLINE, 0, 0, price))
   {
      Print(__FUNCTION__,
            ": failed to create a horizontal line! Error code = ", GetLastError());
      return false;
   }
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_COLOR, clr);
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_STYLE, style);
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_WIDTH, width);
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_BACK, true);
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_SELECTABLE, selection);
   ObjectSetInteger(chart_ID, OBJNAME, OBJPROP_SELECTED, selection);
   return true;
}
//+------------------------------------------------------------------+
