// Failed Breakout Retest Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Closed-bar fixed-level failed-breakout retest signals. Premium indicators are for TradingView."
#property indicator_chart_window
#property indicator_buffers 6
#property indicator_plots 5

input int StructureLookback = 48;
input int ReturnWindow = 12;
input int RetestWindow = 18;
input bool ShowSetupLevels = true;
input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int atrLength = 21;
const double breakoutThreshold = 0.20;
const double insideThreshold = 0.15;
const double touchDistance = 0.15;
const double farthestClose = 1.25;
const double minimumBody = 0.10;
const color buyInk = C'1,130,8';
const color sellInk = C'209,34,8';

double buy[], sell[], returned[], phase[], frozen[], atr[];
int side, breakoutBar, recoveryBar, processed;
double level, volatility;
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
   ObjectSetInteger(0, name, OBJPROP_COLOR, C'124,127,132');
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
   if(StructureLookback<10 || StructureLookback>300 || ReturnWindow<1 || ReturnWindow>60 || RetestWindow<1 || RetestWindow>80)
      return INIT_PARAMETERS_INCORRECT;
   SetIndexBuffer(0, buy, INDICATOR_DATA);
   SetIndexBuffer(1, sell, INDICATOR_DATA);
   SetIndexBuffer(2, returned, INDICATOR_DATA);
   SetIndexBuffer(3, phase, INDICATOR_DATA);
   SetIndexBuffer(4, frozen, INDICATOR_DATA);
   SetIndexBuffer(5, atr, INDICATOR_CALCULATIONS);
   Plot(0, "Buy", DRAW_ARROW, buyInk, 233);
   Plot(1, "Sell", DRAW_ARROW, sellInk, 234);
   Plot(2, "Return inside", DRAW_NONE, clrNONE, 0);
   Plot(3, "Setup phase", DRAW_NONE, clrNONE, 0);
   Plot(4, "Frozen setup level", DRAW_NONE, clrNONE, 0);
   IndicatorSetString(INDICATOR_SHORTNAME, "Failed Breakout Retest [Harmony Algo]");
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);
   instance = "FBRT_"+IntegerToString(ChartID())+"_"+IntegerToString((long)GetMicrosecondCount())+"_";
   side = 0;
   processed = -1;
   lastOpen = 0;
   Branding();
   return INIT_SUCCEEDED;
}

void DrawLevel(const string name, const datetime from, const datetime to, const color ink)
{
   if(ObjectFind(0, name) < 0) ObjectCreate(0, name, OBJ_TREND, 0, from, level, to, level);
   else ObjectMove(0, name, 1, to, level);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_COLOR, ink);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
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

int OnCalculate(const int total, const int previous, const datetime &time[], const double &open[],
                const double &high[], const double &low[], const double &close[], const long &ticks[],
                const long &volume[], const int &spread[])
{
   if(total < 2) return 0;
   ArraySetAsSeries(time, false); ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false); ArraySetAsSeries(low, false); ArraySetAsSeries(close, false);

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
      processed = -1;
   }

   for(int i = processed+1; i <= latestClosed; i++)
   {
      double trueRange = high[i]-low[i];
      if(i>0) trueRange = MathMax(trueRange, MathMax(MathAbs(high[i]-close[i-1]), MathAbs(low[i]-close[i-1])));
      if(i==0) atr[i] = trueRange;
      else if(i<atrLength) atr[i] = atr[i-1]+trueRange;
      else if(i==atrLength) atr[i] = (atr[i-1]/atrLength*(atrLength-1)+trueRange)/atrLength;
      else atr[i] = (atr[i-1]*(atrLength-1)+trueRange)/atrLength;

      buy[i] = sell[i] = EMPTY_VALUE;
      returned[i] = 0;
      if(side==0)
      {
         const double priorAtr = i==atrLength ? atr[i-1]/atrLength : i>atrLength ? atr[i-1] : 0.0;
         if(i>=StructureLookback && priorAtr>0)
         {
            double ceiling=high[i-1], floor=low[i-1];
            for(int j=i-2; j>=i-StructureLookback; j--)
            {
               ceiling=MathMax(ceiling, high[j]);
               floor=MathMin(floor, low[j]);
            }
            if(close[i]>=ceiling+breakoutThreshold*priorAtr) { side=1; level=ceiling; }
            else if(close[i]<=floor-breakoutThreshold*priorAtr) { side=-1; level=floor; }
            if(side!=0)
            {
               breakoutBar=i;
               recoveryBar=-1;
               volatility=priorAtr;
            }
         }
      }
      else
      {
         const double distance = side*(level-close[i])/volatility;
         bool finished = false;
         bool signal = false;
         if(recoveryBar<0)
         {
            if(i-breakoutBar>ReturnWindow) finished=true;
            else if(distance>=insideThreshold) { recoveryBar=i; returned[i]=1; }
         }
         else if(i-recoveryBar>RetestWindow || distance<=-breakoutThreshold) finished=true;
         else
         {
            const double extreme=side==1?high[i]:low[i];
            const bool inside=side*(level-close[i-1])>=0 && side*(level-open[i])>=0;
            const bool touched=side*(level-extreme)<=touchDistance*volatility;
            const bool body=side*(open[i]-close[i])>=minimumBody*volatility;
            signal=inside && touched && body && distance>=insideThreshold && distance<=farthestClose;
            finished=signal;
         }
         if(finished)
         {
            const string name=instance+"level_"+IntegerToString((long)time[breakoutBar]);
            if(signal)
            {
               const bool isBuy=side==-1;
               const double arrowPrice=isBuy?low[i]-.18*volatility:high[i]+.18*volatility;
               if(isBuy) buy[i]=arrowPrice; else sell[i]=arrowPrice;
               const double captionPrice=isBuy?arrowPrice-.15*volatility:arrowPrice+.15*volatility;
               DrawSignal(time[i], captionPrice, isBuy);
               if(ShowSetupLevels)
               {
                  const datetime end=i+5<total?time[i+5]:time[i]+5*PeriodSeconds(_Period);
                  DrawLevel(name,time[breakoutBar],end,isBuy?buyInk:sellInk);
                  RemoveOlder(levelNames, name, 24);
               }
            }
            else ObjectDelete(0, name);
            side=0;
         }
      }
      phase[i]=side*(side!=0 && recoveryBar>=0 ? 2 : 1);
      frozen[i]=side!=0?level:EMPTY_VALUE;
   }
   processed=latestClosed;
   buy[total-1]=sell[total-1]=EMPTY_VALUE;
   returned[total-1]=0;
   phase[total-1]=phase[latestClosed];
   frozen[total-1]=frozen[latestClosed];
   if(side!=0 && ShowSetupLevels)
      DrawLevel(instance+"level_"+IntegerToString((long)time[breakoutBar]), time[breakoutBar], time[total-1], C'124,127,132');
   if(notify && (buy[latestClosed]!=EMPTY_VALUE || sell[latestClosed]!=EMPTY_VALUE))
   {
      const string direction=buy[latestClosed]!=EMPTY_VALUE?"Buy":"Sell";
      const string message="Failed Breakout Retest: "+direction+" "+_Symbol+" "+EnumToString(_Period)+" at "+DoubleToString(close[latestClosed],_Digits);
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
