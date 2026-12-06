#ifndef BOLLINGER_TABLE_VIEW_MQH
#define BOLLINGER_TABLE_VIEW_MQH

// Table drawing, instance-local display cache. No SMA calculation.
ENUM_TIMEFRAMES Timeframes[9] = {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30,
                               PERIOD_H1, PERIOD_H4, PERIOD_D1, PERIOD_W1, PERIOD_MN1};
string TimeframeNames[9] = {"M1", "M5", "M15", "M30", "H1", "H4", "D1", "W1", "MN1"};
bool TimeframeEnabled[9];
int SelectedCount = 0;
string Prefix = "";
string LastValidText[9];
color LastValidColor[9];
datetime LastValidTime[9];
bool RowFresh[9];
bool TableNeedsRepair = false;
bool LayoutCheckPending = false;
datetime LastRepairLog = 0;
datetime NextAuditTime = 0;
datetime PublishedTime[9]; // Last timestamp sent to the tooltip.
string QueuedText[9], QueuedTooltip[9];
color QueuedColor[9];
bool QueuedColorKnown[9];

string InstanceKey(const string prefix) { return prefix + "Owner"; }

void RemoveOrphanTables()
{
   string chart_id = IntegerToString(ChartID()) + "_";
   string candidates[];
   int count = 0;
   int objects = ObjectsTotal(0, 0, -1);
   for(int i = 0; i < objects; i++)
   {
      string name = ObjectName(0, i, 0, -1);
      int length = StringLen(name);
      string candidate;
      if(StringFind(name, "BBT3_") == 0 && length > 10 &&
         StringSubstr(name, length - 10) == "Background")
      {
         candidate = StringSubstr(name, 0, length - 10);
         if(candidate != Prefix && StringFind(candidate, "BBT3_" + chart_id) == 0 &&
            GlobalVariableCheck(InstanceKey(candidate))) continue;
      }
      else
      {
         if(StringFind(name, "BBT_") != 0 || length <= 5 ||
            StringSubstr(name, length - 5) != "State") continue;
         string marker = ObjectGetString(0, name, OBJPROP_TEXT);
         if(StringFind(marker, "active|BBT2|") != 0 &&
            StringFind(marker, "pending|BBT2|") != 0) continue;
         candidate = StringSubstr(name, 0, length - 5);
         if(StringFind(candidate, "BBT_" + chart_id) == 0 &&
            GlobalVariableCheck(candidate + "Released")) continue;
      }
      if(ArrayResize(candidates, count + 1, 16) != count + 1) break;
      candidates[count++] = candidate;
   }
   for(int i = 0; i < count; i++)
      ObjectsDeleteAll(0, candidates[i]);
}

void ForgetQueuedDisplay()
{
   for(int i = 0; i < 9; i++)
   {
      QueuedText[i] = ""; QueuedTooltip[i] = "";
      QueuedColorKnown[i] = false;
   }
}

void ConfigureTimeframes()
{
   TimeframeEnabled[0] = InpShowM1;
   TimeframeEnabled[1] = InpShowM5;
   TimeframeEnabled[2] = InpShowM15;
   TimeframeEnabled[3] = InpShowM30;
   TimeframeEnabled[4] = InpShowH1;
   TimeframeEnabled[5] = InpShowH4;
   TimeframeEnabled[6] = InpShowD1;
   TimeframeEnabled[7] = InpShowW1;
   TimeframeEnabled[8] = InpShowMN1;
   SelectedCount = 0;
   for(int i = 0; i < 9; i++)
      if(TimeframeEnabled[i]) SelectedCount++;
}

bool SetText(const string name, const ENUM_OBJECT_PROPERTY_STRING property, const string value)
{
   return ObjectSetString(0, name, property, value);
}

bool SetNumber(const string name, const ENUM_OBJECT_PROPERTY_INTEGER property, const long value)
{
   return ObjectSetInteger(0, name, property, value);
}

bool EnsureObject(const string name, const ENUM_OBJECT type)
{
   bool exists = ObjectFind(0, name) >= 0;
   if(exists && ObjectGetInteger(0, name, OBJPROP_TYPE) != type)
   {
      if(!ObjectDelete(0, name)) return false;
      exists = false;
   }
   return exists || ObjectCreate(0, name, type, 0, 0, 0);
}

bool CreateLabel(const string suffix, const string text, const int x, const int y)
{
   string name = Prefix + suffix;
   if(!EnsureObject(name, OBJ_LABEL)) return false;
   bool ok = SetNumber(name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ok = SetNumber(name, OBJPROP_ANCHOR, ANCHOR_LEFT_UPPER) && ok;
   ok = SetNumber(name, OBJPROP_XDISTANCE, x) && ok;
   ok = SetNumber(name, OBJPROP_YDISTANCE, y) && ok;
   ok = SetNumber(name, OBJPROP_FONTSIZE, InpFontSize) && ok;
   ok = SetNumber(name, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS) && ok;
   ok = SetNumber(name, OBJPROP_COLOR, clrWhite) && ok;
   ok = SetNumber(name, OBJPROP_SELECTABLE, false) && ok;
   ok = SetNumber(name, OBJPROP_HIDDEN, true) && ok;
   ok = SetText(name, OBJPROP_FONT, "Consolas") && ok;
   ok = SetText(name, OBJPROP_TEXT, text) && ok;
   return ok;
}

string RowText(const int row)
{
   if(LastValidText[row] == "") return "Loading...";
   datetime now = TimeLocal();
   bool stale = !RowFresh[row] && (now < LastValidTime[row] || now - LastValidTime[row] >= 3);
   return LastValidText[row] + (stale ? " *" : "");
}

string RowTooltip(const int row)
{
   if(LastValidText[row] == "") return "Waiting for initial data";
   return "Updated " + TimeToString(PublishedTime[row], TIME_DATE | TIME_SECONDS) +
          (RowFresh[row] ? " | Live" : " | Waiting for data (* = cached)");
}

bool CreateTable()
{
   TableNeedsRepair = true;
   int row_height = InpFontSize * 2 + 4;
   string background = Prefix + "Background";
   if(!EnsureObject(background, OBJ_RECTANGLE_LABEL)) return false;
   bool ok = SetNumber(background, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ok = SetNumber(background, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS) && ok;
   ok = SetNumber(background, OBJPROP_XDISTANCE, InpTableX) && ok;
   ok = SetNumber(background, OBJPROP_YDISTANCE, InpTableY) && ok;
   ok = SetNumber(background, OBJPROP_XSIZE, InpFontSize * 22) && ok;
   ok = SetNumber(background, OBJPROP_YSIZE, row_height * (SelectedCount + 2) + 12) && ok;
   ok = SetNumber(background, OBJPROP_BGCOLOR, C'24,28,34') && ok;
   ok = SetNumber(background, OBJPROP_BORDER_TYPE, BORDER_FLAT) && ok;
   ok = SetNumber(background, OBJPROP_COLOR, clrDimGray) && ok;
   ok = SetNumber(background, OBJPROP_SELECTABLE, false) && ok;
   ok = SetNumber(background, OBJPROP_HIDDEN, true) && ok;
   int left = InpTableX + 10, value_x = left + InpFontSize * 6, top = InpTableY + 6;
   ok = CreateLabel("Title", "BB", left, top) && ok;
   ok = CreateLabel("TF", "TF", left, top + row_height) && ok;
   ok = CreateLabel("Middle", "Middle BB", value_x, top + row_height) && ok;
   int row = 0;
   for(int i = 0; i < 9; i++)
   {
      if(!TimeframeEnabled[i]) continue;
      int y = top + (row + 2) * row_height;
      ok = CreateLabel("TF" + IntegerToString(i), TimeframeNames[i], left, y) && ok;
      string suffix = "Value" + IntegerToString(i), name = Prefix + suffix;
      ok = CreateLabel(suffix, RowText(i), value_x, y) && ok;
      ok = SetNumber(name, OBJPROP_COLOR, LastValidText[i] == "" ? clrSilver : LastValidColor[i]) && ok;
      ok = SetText(name, OBJPROP_TOOLTIP, RowTooltip(i)) && ok;
      row++;
   }
   LayoutCheckPending = true;
   TableNeedsRepair = !ok;
   return ok;
}

bool TableObjectsReady()
{
   string names[4] = {"Background", "Title", "TF", "Middle"};
   for(int i = 0; i < 4; i++)
      if(ObjectFind(0, Prefix + names[i]) < 0 ||
         ObjectGetInteger(0, Prefix + names[i], OBJPROP_TYPE) != (i == 0 ? OBJ_RECTANGLE_LABEL : OBJ_LABEL))
         return false;
   for(int i = 0; i < 9; i++)
   {
      if(!TimeframeEnabled[i]) continue;
      string suffixes[2] = {"TF", "Value"};
      for(int k = 0; k < 2; k++)
      {
         string name = Prefix + suffixes[k] + IntegerToString(i);
         if(ObjectFind(0, name) < 0 || ObjectGetInteger(0, name, OBJPROP_TYPE) != OBJ_LABEL) return false;
      }
   }
   return true;
}

bool LabelLayoutReady(const string suffix, const int x, const int y)
{
   string name = Prefix + suffix;
   return ObjectGetInteger(0, name, OBJPROP_XDISTANCE) == x &&
          ObjectGetInteger(0, name, OBJPROP_YDISTANCE) == y &&
          ObjectGetInteger(0, name, OBJPROP_TIMEFRAMES) == OBJ_ALL_PERIODS;
}

bool TableLayoutReady()
{
   // One deferred layout check after a build, never a readback after each setter.
   int height = InpFontSize * 2 + 4, left = InpTableX + 10, top = InpTableY + 6;
   int value_x = left + InpFontSize * 6;
   string background = Prefix + "Background";
   if(ObjectGetInteger(0, background, OBJPROP_XDISTANCE) != InpTableX ||
      ObjectGetInteger(0, background, OBJPROP_YDISTANCE) != InpTableY ||
      ObjectGetInteger(0, background, OBJPROP_XSIZE) != InpFontSize * 22 ||
      ObjectGetInteger(0, background, OBJPROP_YSIZE) != height * (SelectedCount + 2) + 12 ||
      ObjectGetInteger(0, background, OBJPROP_TIMEFRAMES) != OBJ_ALL_PERIODS ||
      !LabelLayoutReady("Title", left, top) || !LabelLayoutReady("TF", left, top + height) ||
      !LabelLayoutReady("Middle", value_x, top + height)) return false;
   int row = 0;
   for(int i = 0; i < 9; i++)
   {
      if(!TimeframeEnabled[i]) continue;
      int y = top + (row + 2) * height;
      if(!LabelLayoutReady("TF" + IntegerToString(i), left, y) ||
         !LabelLayoutReady("Value" + IntegerToString(i), value_x, y)) return false;
      row++;
   }
   return true;
}

color SignalColor(const ENUM_BB_SIGNAL signal)
{
   switch(signal)
   {
      case BB_ABOVE:        return clrLimeGreen;
      case BB_BELOW:        return clrRed;
      case BB_GOLDEN_CROSS: return clrDodgerBlue;
      case BB_DEAD_CROSS:   return clrOrange;
      default:             return clrSilver;
   }
}

bool ReadTableRow(const int row, string &text, color &tint)
{
   double previous_close, previous_middle, current_close, current_middle;
   if(!Data.ReadRow(row, Timeframes[row], previous_close, previous_middle,
                    current_close, current_middle)) return false;
   text = DoubleToString(current_middle, _Digits);
   tint = SignalColor(BollingerSignal(previous_close, previous_middle, current_close, current_middle));
   return true;
}

void RefreshTable()
{
   if(SelectedCount == 0) return;
   if(Prefix == "")
   {
      string candidate = "BBT3_" + IntegerToString(ChartID()) + "_" +
                         IntegerToString((long)GetMicrosecondCount()) + "_";
      if(!GlobalVariableTemp(InstanceKey(candidate))) return;
      Prefix = candidate;
      RemoveOrphanTables();
      TableNeedsRepair = true;
   }
   datetime now = TimeLocal();
   for(int i = 0; i < 9; i++)
   {
      if(!TimeframeEnabled[i]) continue;
      string text; color tint;
      bool was_fresh = RowFresh[i];
      RowFresh[i] = ReadTableRow(i, text, tint);
      if(RowFresh[i])
      {
         if(LastValidText[i] != text || LastValidColor[i] != tint ||
            now < PublishedTime[i] || now - PublishedTime[i] >= 5)
            PublishedTime[i] = now;
         LastValidText[i] = text; LastValidColor[i] = tint; LastValidTime[i] = now;
      }
      else if(was_fresh)
         PublishedTime[i] = LastValidTime[i];
   }
   bool audit = LayoutCheckPending || TableNeedsRepair || now >= NextAuditTime || now < NextAuditTime - 5;
   bool ready = !audit || TableObjectsReady();
   bool deferred_failure = false;
   if(LayoutCheckPending)
   {
      ready = ready && TableLayoutReady();
      deferred_failure = !ready;
      LayoutCheckPending = false;
   }
   if(audit)
   {
      // Reconcile dropped commands/external edits in a bounded five-second audit.
      // Ordinary one-second refreshes need no ObjectFind/Get/ObjectsTotal calls.
      if(ready)
      {
         for(int i = 0; i < 9; i++)
         {
            if(!TimeframeEnabled[i]) continue;
            string name = Prefix + "Value" + IntegerToString(i);
            QueuedText[i] = ObjectGetString(0, name, OBJPROP_TEXT);
            QueuedColor[i] = (color)ObjectGetInteger(0, name, OBJPROP_COLOR);
            QueuedColorKnown[i] = true;
            QueuedTooltip[i] = ObjectGetString(0, name, OBJPROP_TOOLTIP);
         }
      }
      NextAuditTime = now + 5;
   }
   bool changed = TableNeedsRepair || !ready;
   if(changed)
   {
      // GUI failures are retried here; they must never disable BB plot buffers.
      bool queued = CreateTable();
      ForgetQueuedDisplay();
      if((!queued || deferred_failure) && (LastRepairLog == 0 || TimeLocal() - LastRepairLog >= 30))
      {
         PrintFormat("BollingerTable: table repair incomplete; retrying (error=%d)", GetLastError());
         LastRepairLog = TimeLocal();
      }
      ChartRedraw(0);
      return; // Verify the batch on the next timer, after chart rendering.
   }
   for(int i = 0; i < 9; i++)
   {
      if(!TimeframeEnabled[i]) continue;
      string name = Prefix + "Value" + IntegerToString(i), text = RowText(i);
      color tint = LastValidText[i] == "" ? clrSilver : LastValidColor[i];
      if(QueuedText[i] != text && ObjectSetString(0, name, OBJPROP_TEXT, text))
      { QueuedText[i] = text; changed = true; }
      if((!QueuedColorKnown[i] || QueuedColor[i] != tint) && ObjectSetInteger(0, name, OBJPROP_COLOR, tint))
      { QueuedColor[i] = tint; QueuedColorKnown[i] = true; changed = true; }
      string tooltip = RowTooltip(i);
      if(QueuedTooltip[i] != tooltip && ObjectSetString(0, name, OBJPROP_TOOLTIP, tooltip))
         QueuedTooltip[i] = tooltip;
   }
   if(changed) ChartRedraw(0);
}


#endif
