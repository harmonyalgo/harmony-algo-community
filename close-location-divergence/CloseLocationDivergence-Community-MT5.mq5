// Close Location Divergence Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Compares swing lows and highs by where their candles closed inside the bar range. Closed-bar signals."
#property indicator_chart_window
#property indicator_buffers 7
#property indicator_plots 6
#define COMMUNITY_EDITION

input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int AtrLength = 14;
const double TurnATR = 1.5;
const double MinimumShift = 0.10;
const int ExpiryBars = 30;
const int MaxDrawings = 200;
const color BuyColor = C'1,130,8';
const color SellColor = C'209,34,8';
const color AmberColor = C'214,160,68';
const color GreyColor = C'122,133,151';
const color FaintColor = C'78,86,100';
const color ScoreColor = C'240,199,119';
const color BrandColor = C'147,151,159';

double Invalid[], Target[], Buy[], Sell[], SignalEvent[], SwingDirection[], Atr[];
int direction, extremeBar, lastLowBar, lastHighBar, side, expiry, targets, invalidations, unresolved, processed;
double runLow, lowUnit, runHigh, highUnit, extreme, extremeUnit, extremeScore;
double lastLow, lastLowScore, lastHigh, lastHighScore, invalid, target;
bool runKnown;
datetime lastOpen;
string prefix, lineNames[], labelNames[], signalNames[];

void Plot(const int index, const string caption, const ENUM_DRAW_TYPE style, const color ink, const int width=1, const int glyph=0)
{
   PlotIndexSetString(index,PLOT_LABEL,caption);
   PlotIndexSetInteger(index,PLOT_DRAW_TYPE,style);
   PlotIndexSetInteger(index,PLOT_LINE_COLOR,ink);
   PlotIndexSetInteger(index,PLOT_LINE_WIDTH,width);
   PlotIndexSetDouble(index,PLOT_EMPTY_VALUE,EMPTY_VALUE);
   if(style==DRAW_ARROW) PlotIndexSetInteger(index,PLOT_ARROW,glyph);
}

void Label(const string suffix,const string message,const int x,const int y,const int size,const color ink,const ENUM_ANCHOR_POINT align=ANCHOR_CENTER)
{
   const string name=prefix+suffix;
   if(ObjectFind(0,name)<0) ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,align);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,name,OBJPROP_COLOR,ink);
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetString(0,name,OBJPROP_TEXT,message);
}

void Panel()
{
   const int width=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS,0);
   const int height=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
#ifdef COMMUNITY_EDITION
   Label("brand","Harmony Algo",width/2,height/2-11,13,BrandColor);
   Label("site","Explore premium indicators at harmonyalgo.com",width/2,height/2+11,9,BrandColor);
#endif
   int top=26;
   const int right=width-105;
#ifdef COMMUNITY_EDITION
   Label("panel_brand","Harmony Algo  |  harmonyalgo.com",right,top,9,BrandColor,ANCHOR_RIGHT);
   top+=25;
#endif
   const color textInk=(color)ChartGetInteger(0,CHART_COLOR_FOREGROUND);
   const string state=side==1?"Buy active | 1R or invalidation":side==-1?"Sell active | 1R or invalidation":
                      direction==1?"Rising swing | watching highs":direction==-1?"Falling swing | watching lows":
                      "Waiting for first swing";
   Label("state",state,right,top,10,textInk,ANCHOR_RIGHT);
   Label("record","Past signals: "+IntegerToString(targets)+" 1R first | "+IntegerToString(invalidations)+
         " invalidated | "+IntegerToString(unresolved)+" no result",right,top+25,9,ScoreColor,ANCHOR_RIGHT);
}

void Keep(string &names[],const string name)
{
   int n=ArraySize(names);
   if(n==MaxDrawings)
   {
      ObjectDelete(0,names[0]);
      for(int j=1;j<n;j++) names[j-1]=names[j];
      n--;
   }
   ArrayResize(names,n+1);
   names[n]=name;
}

void PairLine(const datetime from,const double fromPrice,const datetime to,const double toPrice,const bool diverging)
{
   const string name=prefix+"pair_"+IntegerToString((long)to);
   ObjectCreate(0,name,OBJ_TREND,0,from,fromPrice,to,toPrice);
   ObjectSetInteger(0,name,OBJPROP_COLOR,diverging?AmberColor:FaintColor);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,diverging?2:1);
   ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   Keep(lineNames,name);
}

void Text(string &names[],const string kind,const datetime when,const double price,const string message,
          const color ink,const ENUM_ANCHOR_POINT align,const int size)
{
   const string name=prefix+kind+"_"+IntegerToString((long)when);
   ObjectCreate(0,name,OBJ_TEXT,0,when,price);
   ObjectSetString(0,name,OBJPROP_TEXT,message);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,align);
   ObjectSetInteger(0,name,OBJPROP_COLOR,ink);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   Keep(names,name);
}

double Location(const int i,const double &high[],const double &low[],const double &close[])
{
   return high[i]>low[i]?(close[i]-low[i])/(high[i]-low[i]):0.5;
}

int OnInit()
{
   SetIndexBuffer(0,Invalid,INDICATOR_DATA); SetIndexBuffer(1,Target,INDICATOR_DATA);
   SetIndexBuffer(2,Buy,INDICATOR_DATA); SetIndexBuffer(3,Sell,INDICATOR_DATA);
   SetIndexBuffer(4,SignalEvent,INDICATOR_DATA); SetIndexBuffer(5,SwingDirection,INDICATOR_DATA);
   SetIndexBuffer(6,Atr,INDICATOR_CALCULATIONS);
   Plot(0,"Closing invalidation",DRAW_LINE,GreyColor);
   Plot(1,"1R target",DRAW_LINE,AmberColor);
   Plot(2,"Buy",DRAW_ARROW,BuyColor,1,233); Plot(3,"Sell",DRAW_ARROW,SellColor,1,234);
   Plot(4,"Signal event",DRAW_NONE,clrNONE); Plot(5,"Swing direction",DRAW_NONE,clrNONE);
#ifdef COMMUNITY_EDITION
   IndicatorSetString(INDICATOR_SHORTNAME,"Close Location Divergence [Harmony Algo]");
#else
   IndicatorSetString(INDICATOR_SHORTNAME,"Close Location Divergence");
#endif
   IndicatorSetInteger(INDICATOR_DIGITS,_Digits);
   prefix="CLD_"+IntegerToString(ChartID())+"_"+IntegerToString((long)GetMicrosecondCount())+"_";
   processed=-1;
   lastOpen=0;
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   ObjectsDeleteAll(0,prefix);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id==CHARTEVENT_CHART_CHANGE && processed>=0)
      Panel();
}

int OnCalculate(const int total,const int previous,const datetime &time[],const double &open[],
                const double &high[],const double &low[],const double &close[],const long &ticks[],
                const long &volume[],const int &spread[])
{
   if(total<2) return 0;
   ArraySetAsSeries(time,false); ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false); ArraySetAsSeries(close,false);
   const int latest=total-2;
   const bool newBar=lastOpen>0 && time[total-1]>lastOpen;
   if(previous==total && !newBar && lastOpen==time[total-1]) return total;
   const bool notify=previous>0 && newBar && time[latest]==lastOpen;
   const bool reset=previous==0 || processed<0 || processed>=total-1 || (previous==total&&newBar);
   lastOpen=time[total-1];
   if(reset)
   {
      ObjectsDeleteAll(0,prefix+"pair_");
      ObjectsDeleteAll(0,prefix+"score_");
      ObjectsDeleteAll(0,prefix+"signal_");
      ArrayResize(lineNames,0); ArrayResize(labelNames,0); ArrayResize(signalNames,0);
      direction=0; side=0; targets=invalidations=unresolved=0;
      runKnown=false; lastLowBar=lastHighBar=-1;
      processed=-1;
   }
   for(int i=processed+1;i<=latest;i++)
   {
      const double tr=i==0?high[i]-low[i]:
         MathMax(high[i]-low[i],MathMax(MathAbs(high[i]-close[i-1]),MathAbs(low[i]-close[i-1])));
      if(i==0) Atr[i]=tr;
      else if(i<AtrLength-1) Atr[i]=Atr[i-1]+tr;
      else if(i==AtrLength-1) Atr[i]=(Atr[i-1]+tr)/AtrLength;
      else Atr[i]=Atr[i-1]+(tr-Atr[i-1])/AtrLength;

      int event=0;
      if(i>=AtrLength)
      {
         const double unit=Atr[i-1];
         const double lowScore=(Location(i,high,low,close)+Location(i-1,high,low,close)+Location(i-2,high,low,close))/3.0;
         if(side!=0)
         {
            if(side*(close[i]-invalid)<0)
            {
               invalidations++; side=0;
            }
            else if(side*(close[i]-target)>=0)
            {
               targets++; side=0;
            }
            else if(i>=expiry)
            {
               unresolved++; side=0;
            }
         }
         if(direction==0)
         {
            if(!runKnown)
            {
               runLow=runHigh=close[i]; lowUnit=highUnit=unit; runKnown=true;
            }
            else
            {
               if(close[i]<runLow) { runLow=close[i]; lowUnit=unit; }
               if(close[i]>runHigh) { runHigh=close[i]; highUnit=unit; }
               direction=close[i]-runLow>=TurnATR*lowUnit?1:runHigh-close[i]>=TurnATR*highUnit?-1:0;
               if(direction!=0)
               {
                  extreme=close[i]; extremeUnit=unit;
                  extremeScore=direction==1?1-lowScore:lowScore; extremeBar=i;
               }
            }
         }
         else if(direction*(close[i]-extreme)>0)
         {
            extreme=close[i]; extremeUnit=unit;
            extremeScore=direction==1?1-lowScore:lowScore; extremeBar=i;
         }
         else if(direction*(extreme-close[i])>=TurnATR*extremeUnit)
         {
            const int priorBar=direction==1?lastHighBar:lastLowBar;
            const double priorPrice=direction==1?lastHigh:lastLow;
            const double priorScore=direction==1?lastHighScore:lastLowScore;
            if(priorBar>=0 && direction*(extreme-priorPrice)>0)
            {
               const bool diverging=extremeScore-priorScore>=MinimumShift;
               PairLine(time[priorBar],priorPrice,time[extremeBar],extreme,diverging);
               if(diverging)
               {
                  Text(labelNames,"score",time[extremeBar],extreme,
                       DoubleToString(priorScore,2)+" "+ShortToString(0x2192)+" "+DoubleToString(extremeScore,2),ScoreColor,ANCHOR_RIGHT,8);
                  if(side!=0) unresolved++;
                  side=-direction;
                  invalid=extreme;
                  target=close[i]+side*MathAbs(close[i]-extreme);
                  expiry=i+ExpiryBars;
                  event=side;
                  Text(signalNames,"signal",time[i],side==1?low[i]-0.45*unit:high[i]+0.45*unit,
                       side==1?"Buy":"Sell",side==1?BuyColor:SellColor,side==1?ANCHOR_UPPER:ANCHOR_LOWER,9);
               }
            }
            if(direction==1)
            {
               lastHigh=extreme; lastHighScore=extremeScore; lastHighBar=extremeBar;
            }
            else
            {
               lastLow=extreme; lastLowScore=extremeScore; lastLowBar=extremeBar;
            }
            direction=-direction;
            extreme=close[i]; extremeUnit=unit;
            extremeScore=direction==1?1-lowScore:lowScore; extremeBar=i;
         }
         if(notify && i==latest && event!=0)
         {
            const string message="Close Location Div "+(event==1?"Buy":"Sell")+" | "+_Symbol+" | "+
                                 EnumToString(_Period)+" | "+DoubleToString(close[i],_Digits);
            if(EnablePopupAlerts) Alert(message);
            if(EnablePushAlerts) SendNotification(message);
         }
         Buy[i]=event==1?low[i]-0.2*unit:EMPTY_VALUE;
         Sell[i]=event==-1?high[i]+0.2*unit:EMPTY_VALUE;
      }
      else
         Buy[i]=Sell[i]=EMPTY_VALUE;
      Invalid[i]=side!=0?invalid:EMPTY_VALUE;
      Target[i]=side!=0?target:EMPTY_VALUE;
      SignalEvent[i]=event; SwingDirection[i]=direction;
   }
   processed=latest;
   Invalid[total-1]=side!=0?invalid:EMPTY_VALUE;
   Target[total-1]=side!=0?target:EMPTY_VALUE;
   Buy[total-1]=Sell[total-1]=EMPTY_VALUE;
   SignalEvent[total-1]=0; SwingDirection[total-1]=direction;
   Panel();
   return total;
}
