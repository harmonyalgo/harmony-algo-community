// Pullback Effort Shift Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Closed-bar trend continuation signals after a weakening pullback."
#property indicator_chart_window
#property indicator_buffers 6
#property indicator_plots 4

input int PullbackBlockBars = 4;
input int ConfirmationWindow = 8;
input int BarsBetweenAttempts = 12;
input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int atrLength = 21;
const double emaAlpha = 2.0 / 33.0;
const color buyInk = C'1,130,8';
const color sellInk = C'209,34,8';

double buy[], sell[], setup[], delay[], atr[], basis[];
int side, armed, lastEnd, processed;
double level, guard, frozenUnit;
datetime lastOpen;
string instance, levelNames[], labelNames[];

void RemoveOlder(string &names[], const string name, const int capacity)
{
   int count = ArraySize(names);
   if(count == capacity)
   {
      ObjectDelete(0, names[0]);
      for(int j = 1; j < count; j++) names[j-1] = names[j];
      count--;
   }
   ArrayResize(names, count+1);
   names[count] = name;
}

void SetLabel(const string name, const string message, const int x, const int y, const int size)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_CENTER);
   ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_COLOR, C'147,151,159');
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetString(0, name, OBJPROP_TEXT, message);
}

// COMMUNITY_BRANDING_BEGIN
void Branding()
{
   int x = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS, 0)/2;
   int y = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0)/2;
   SetLabel(instance+"brand", "Harmony Algo", x, y-12, 13);
   SetLabel(instance+"site", "Explore premium indicators at harmonyalgo.com", x, y+12, 9);
}
// COMMUNITY_BRANDING_END

void Plot(const int index, const string caption, const ENUM_DRAW_TYPE type, const color ink, const int arrow)
{
   PlotIndexSetString(index, PLOT_LABEL, caption);
   PlotIndexSetInteger(index, PLOT_DRAW_TYPE, type);
   PlotIndexSetDouble(index, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   if(type == DRAW_ARROW)
   {
      PlotIndexSetInteger(index, PLOT_LINE_COLOR, ink);
      PlotIndexSetInteger(index, PLOT_ARROW, arrow);
   }
}

int OnInit()
{
   if(PullbackBlockBars < 3 || PullbackBlockBars > 12 ||
      ConfirmationWindow < 2 || ConfirmationWindow > 24 ||
      BarsBetweenAttempts < 0 || BarsBetweenAttempts > 50)
      return INIT_PARAMETERS_INCORRECT;

   SetIndexBuffer(0, buy, INDICATOR_DATA);
   SetIndexBuffer(1, sell, INDICATOR_DATA);
   SetIndexBuffer(2, setup, INDICATOR_DATA);
   SetIndexBuffer(3, delay, INDICATOR_DATA);
   SetIndexBuffer(4, atr, INDICATOR_CALCULATIONS);
   SetIndexBuffer(5, basis, INDICATOR_CALCULATIONS);
   Plot(0, "Buy", DRAW_ARROW, buyInk, 233);
   Plot(1, "Sell", DRAW_ARROW, sellInk, 234);
   Plot(2, "Setup", DRAW_NONE, clrNONE, 0);
   Plot(3, "Bars to confirm", DRAW_NONE, clrNONE, 0);
   IndicatorSetString(INDICATOR_SHORTNAME, "Pullback Effort Shift [Harmony Algo]");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   instance = "PES_" + IntegerToString(ChartID()) + "_" + IntegerToString((long)GetMicrosecondCount()) + "_";
   side = 0;
   armed = lastEnd = processed = -1;
   lastOpen = 0;
   Branding();
   return INIT_SUCCEEDED;
}

void DrawLevel(const string name, const datetime from, const datetime to, const color ink, const bool confirmed)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_TREND, 0, from, level, to, level);
   else ObjectMove(0, name, 1, to, level);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_COLOR, ink);
   ObjectSetInteger(0, name, OBJPROP_STYLE, confirmed ? STYLE_SOLID : STYLE_DASH);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
}

void DrawSignal(const datetime when, const double price, const bool isBuy)
{
   const string name = instance+"signal_"+IntegerToString((long)when);
   ObjectCreate(0, name, OBJ_TEXT, 0, when, price);
   ObjectSetString(0, name, OBJPROP_TEXT, isBuy?"Buy":"Sell");
   ObjectSetString(0, name, OBJPROP_FONT, "Arial");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 9);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, isBuy?ANCHOR_UPPER:ANCHOR_LOWER);
   ObjectSetInteger(0, name, OBJPROP_COLOR, isBuy?buyInk:sellInk);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   RemoveOlder(labelNames, name, 350);
}

// Harmony Algo | harmonyalgo.com — qualify price travel across two pullback blocks.
bool TryArm(const int bar, const double unit, const double &high[], const double &low[], const double &close[])
{
   const int leg = PullbackBlockBars;
   const int midpoint = bar-leg;
   const int start = bar-2*leg;
   if(start < 32 || unit <= 0 || (lastEnd >= 0 && bar-lastEnd <= BarsBetweenAttempts))
      return false;

   const double trendMove = close[start]-close[start-32];
   const double trendTilt = basis[start]-basis[start-12];
   const double trendDist = close[start]-basis[start];
   const int trend = trendMove >= 2.5*unit && trendTilt >= 0.5*unit && trendDist >= 0.5*unit ? 1 :
                     trendMove <= -2.5*unit && trendTilt <= -0.5*unit && trendDist <= -0.5*unit ? -1 : 0;
   const double firstMove = close[midpoint]-close[start];
   const double secondMove = close[bar]-close[midpoint];
   if(trend == 0 || -trend*firstMove < 0.45*unit || -trend*secondMove < 0.10*unit ||
      -trend*(close[bar]-close[start]) > 2.75*unit)
      return false;

   double firstPath = 0, secondPath = 0;
   for(int j = start+1; j <= midpoint; ++j)
      firstPath += MathAbs(close[j]-close[j-1]);
   for(int j = midpoint+1; j <= bar; ++j)
      secondPath += MathAbs(close[j]-close[j-1]);
   const double firstEfficiency = firstPath > 0 ? MathAbs(firstMove)/firstPath : 0;
   const double secondEfficiency = secondPath > 0 ? MathAbs(secondMove)/secondPath : 0;
   if(firstEfficiency < 0.60 || secondEfficiency > 0.65*firstEfficiency)
      return false;

   double recentHigh = high[bar], recentLow = low[bar], pullbackHigh = high[start], pullbackLow = low[start];
   for(int j = start+1; j <= bar; ++j)
   {
      pullbackHigh = MathMax(pullbackHigh, high[j]);
      pullbackLow = MathMin(pullbackLow, low[j]);
      if(j > midpoint)
      {
         recentHigh = MathMax(recentHigh, high[j]);
         recentLow = MathMin(recentLow, low[j]);
      }
   }
   side = trend;
   armed = bar;
   frozenUnit = unit;
   level = side == 1 ? recentHigh : recentLow;
   guard = side == 1 ? pullbackLow : pullbackHigh;
   return true;
}

datetime GuideEnd(const int index, const int total, const datetime &time[])
{
   return index < total ? time[index] : time[total-1] + (index-total+1)*PeriodSeconds(_Period);
}

// Harmony Algo | harmonyalgo.com — process signals and alert eligibility on closed bars.
int OnCalculate(const int total, const int previous, const datetime &time[], const double &open[],
                const double &high[], const double &low[], const double &close[], const long &ticks[],
                const long &volume[], const int &spread[])
{
   if(total < 2) return 0;
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);
   const int latestClosed = total-2;
   const bool newBar = lastOpen > 0 && time[total-1] > lastOpen;
   if(previous == total && lastOpen == time[total-1]) return total;
   const bool reset = previous == 0 || processed < 0 || processed > latestClosed || (previous == total && newBar);
   const bool notify = previous > 0 && newBar && time[latestClosed] == lastOpen;
   lastOpen = time[total-1];
   if(reset)
   {
      ObjectsDeleteAll(0, instance+"level_");
      ObjectsDeleteAll(0, instance+"signal_");
      ArrayResize(levelNames, 0);
      ArrayResize(labelNames, 0);
      side = 0;
      armed = lastEnd = processed = -1;
   }

   for(int i = processed+1; i <= latestClosed; ++i)
   {
      double tr = high[i]-low[i];
      if(i > 0)
         tr = MathMax(tr, MathMax(MathAbs(high[i]-close[i-1]), MathAbs(low[i]-close[i-1])));
      if(i == 0) atr[i] = tr;
      else if(i < atrLength) atr[i] = atr[i-1]+tr;
      else if(i == atrLength) atr[i] = ((atr[i-1]/atrLength)*(atrLength-1)+tr)/atrLength;
      else atr[i] = (atr[i-1]*(atrLength-1)+tr)/atrLength;
      basis[i] = i == 0 ? close[i] : emaAlpha*close[i]+(1-emaAlpha)*basis[i-1];

      buy[i] = sell[i] = EMPTY_VALUE;
      setup[i] = delay[i] = 0;
      if(side != 0)
      {
         const int age = i-armed;
         const double progress = side*(close[i]-level);
         const bool invalid = side*(close[i]-guard) < -0.10*frozenUnit || progress > 1.25*frozenUnit;
         const bool confirms = !invalid && age <= ConfirmationWindow && progress >= 0.08*frozenUnit;
         const string name = instance+"level_"+IntegerToString((long)time[armed]);
         if(confirms)
         {
            const bool isBuy = side == 1;
            if(isBuy) buy[i] = low[i]-0.18*frozenUnit;
            else sell[i] = high[i]+0.18*frozenUnit;
            delay[i] = age;
            DrawSignal(time[i], isBuy ? low[i]-0.33*frozenUnit : high[i]+0.33*frozenUnit, isBuy);
            DrawLevel(name, time[armed], GuideEnd(i+4,total,time), isBuy ? buyInk : sellInk, true);
            RemoveOlder(levelNames, name, 120);
         }
         if(confirms || invalid || age >= ConfirmationWindow)
         {
            if(!confirms) ObjectDelete(0, name);
            side = 0;
            lastEnd = i;
         }
      }
      else if(i >= atrLength)
      {
         const double unit = i == atrLength ? atr[i-1]/atrLength : atr[i-1];
         if(TryArm(i, unit, high, low, close))
            setup[i] = side;
      }
   }
   processed = latestClosed;
   buy[total-1] = sell[total-1] = EMPTY_VALUE;
   setup[total-1] = delay[total-1] = 0;
   if(side != 0)
      DrawLevel(instance+"level_"+IntegerToString((long)time[armed]), time[armed], time[total-1], C'124,127,132', false);
   if(notify && (buy[latestClosed] != EMPTY_VALUE || sell[latestClosed] != EMPTY_VALUE))
   {
      const string direction = buy[latestClosed] != EMPTY_VALUE ? "Buy" : "Sell";
      const string message = "Pullback Effort Shift "+direction+" on "+_Symbol+" ("+EnumToString(_Period)+")";
      if(EnablePopupAlerts) Alert(message);
      if(EnablePushAlerts && !SendNotification(message)) Print("Notification error ", GetLastError());
   }
   return total;
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id==CHARTEVENT_CHART_CHANGE) Branding();
}
void OnDeinit(const int reason)
{
   if(StringLen(instance)>0) ObjectsDeleteAll(0,instance);
}
