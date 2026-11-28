#ifndef BOLLINGER_TABLE_DATA_MQH
#define BOLLINGER_TABLE_DATA_MQH

// Own native handles in one place. Table handles are created lazily by the timer.
class CBollingerData
{
private:
   int                m_chart;
   int                m_rows[9];
   datetime           m_retry[9];
   string             m_symbol;
   ENUM_TIMEFRAMES    m_timeframe;
   int                m_period;
   ENUM_APPLIED_PRICE m_price;

   bool ValidValue(const double value) const
   {
      return MathIsValidNumber(value) && value != EMPTY_VALUE;
   }

   bool SameBar(const MqlRates &left, const MqlRates &right) const
   {
      return left.time == right.time && left.open == right.open &&
             left.high == right.high && left.low == right.low &&
             left.close == right.close && left.tick_volume == right.tick_volume;
   }

   int MiddleHandle(const int row, const ENUM_TIMEFRAMES timeframe)
   {
      if(m_rows[row] != INVALID_HANDLE) return m_rows[row];
      if(timeframe == m_timeframe)
         m_rows[row] = m_chart;
      else if(TimeLocal() >= m_retry[row])
      {
         m_rows[row] = iMA(m_symbol, timeframe, m_period, 0, MODE_SMA, m_price);
         if(m_rows[row] == INVALID_HANDLE)
         {
            if(m_retry[row] == 0)
               PrintFormat("BollingerTable: SMA handle pending for %s (error=%d)", EnumToString(timeframe), GetLastError());
            m_retry[row] = TimeLocal() + 5;
         }
      }
      return m_rows[row];
   }

public:
   CBollingerData()
   {
      m_chart = INVALID_HANDLE;
      ArrayInitialize(m_rows, INVALID_HANDLE);
      ArrayInitialize(m_retry, 0);
   }

   bool Create(const string symbol, const ENUM_TIMEFRAMES timeframe, const int period,
               const double deviation, const ENUM_APPLIED_PRICE price)
   {
      Close();
      m_symbol = symbol; m_timeframe = timeframe; m_period = period; m_price = price;
      m_chart = iBands(symbol, timeframe, period, 0, deviation, price);
      return m_chart != INVALID_HANDLE;
   }

   int ChartHandle() const { return m_chart; }

   void Close()
   {
      for(int i = 0; i < 9; i++)
      {
         if(m_rows[i] != INVALID_HANDLE && m_rows[i] != m_chart) IndicatorRelease(m_rows[i]);
         m_rows[i] = INVALID_HANDLE;
         m_retry[i] = 0;
      }
      if(m_chart != INVALID_HANDLE) IndicatorRelease(m_chart);
      m_chart = INVALID_HANDLE;
   }

   bool ReadRow(const int row, const ENUM_TIMEFRAMES timeframe,
                double &previous_close, double &previous_middle,
                double &current_close, double &current_middle)
   {
      if(row < 0 || row >= 9 || m_chart == INVALID_HANDLE ||
         !TerminalInfoInteger(TERMINAL_CONNECTED)) return false;
      int handle = MiddleHandle(row, timeframe);
      if(handle == INVALID_HANDLE) return false;
      MqlRates before[2], after[2];
      double middle[2];
      // Physical order is oldest first: [0]=shift 1 and [1]=shift 0.
      // Re-read the two candles around CopyBuffer to reject changes during sampling.
      if(CopyRates(m_symbol, timeframe, 0, 2, before) != 2 ||
         BarsCalculated(handle) < m_period + 1 ||
         CopyBuffer(handle, 0, 0, 2, middle) != 2 ||
         CopyRates(m_symbol, timeframe, 0, 2, after) != 2 ||
         !SeriesInfoInteger(m_symbol, timeframe, SERIES_SYNCHRONIZED) ||
         after[1].time != (datetime)SeriesInfoInteger(m_symbol, timeframe, SERIES_LASTBAR_DATE) ||
         after[0].time <= 0 || after[1].time <= after[0].time ||
         !SameBar(before[0], after[0]) || !SameBar(before[1], after[1]) ||
         !ValidValue(after[0].close) || !ValidValue(after[1].close) ||
         !ValidValue(middle[0]) || !ValidValue(middle[1])) return false;
      // This detects observable candle changes; two independent APIs are not an
      // atomic tick snapshot. Native indicator scheduling remains terminal-owned.
      previous_close = after[0].close; previous_middle = middle[0];
      current_close = after[1].close; current_middle = middle[1];
      return true;
   }
};

#endif
