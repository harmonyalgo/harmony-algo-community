// Auction Response Map Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Reversal: after a strong 24-bar move, six candles whose wicks still push with the old trend while their bodies turn against it set a trigger and an invalidation level. A close through the trigger confirms Buy or Sell. Closed-bar signals."
#property indicator_chart_window
#property indicator_buffers 9
#property indicator_plots 6
#define COMMUNITY_EDITION

input int ResponseBars = 6;        // Response bars (4-16)
input int ConfirmationWindow = 8;  // Confirmation window (2-24)
input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int AtrLength = 21;
const int MoveBars = 24;
const int SignalGap = 12;
const int MaxDrawings = 200;
const color BuyColor = C'1,130,8';
const color SellColor = C'209,34,8';
const color BuyWatchColor = C'39,156,121';
const color SellWatchColor = C'212,107,84';
const color PaceColor = C'240,199,119';
const color BrandColor = C'147,151,159';

double Trigger[], TriggerColor[], Guard[], GuardColor[], Buy[], Sell[], SignalEvent[], Lag[], Atr[];
int span, window, direction, armedAt, lastSignal, previousVisible, buys, sells, processed;
double trigger, guard, scale;
datetime lastOpen;
string prefix, signalNames[];

void Plot(const int index, const string caption, const ENUM_DRAW_TYPE style, const int width=1, const int glyph=0)
{
   PlotIndexSetString(index,PLOT_LABEL,caption);
   PlotIndexSetInteger(index,PLOT_DRAW_TYPE,style);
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
   const string state=direction==1?"Buy watch":direction==-1?"Sell watch":"Waiting for a response";
   const string pace=direction==0?"24-bar move + "+IntegerToString(span)+" response bars":
                     IntegerToString(MathMax(0,armedAt+window-processed))+" bars left to close through the trigger";
   Label("state",state,right,top,10,direction==1?BuyWatchColor:direction==-1?SellWatchColor:textInk,ANCHOR_RIGHT);
   Label("pace",pace,right,top+22,9,PaceColor,ANCHOR_RIGHT);
   Label("record","Signals on loaded history: "+IntegerToString(buys)+" Buy | "+IntegerToString(sells)+" Sell",
         right,top+44,9,textInk,ANCHOR_RIGHT);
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

void Text(const datetime when,const double price,const string message,const color ink,const ENUM_ANCHOR_POINT align)
{
   const string name=prefix+"signal_"+IntegerToString((long)when);
   ObjectCreate(0,name,OBJ_TEXT,0,when,price);
   ObjectSetString(0,name,OBJPROP_TEXT,message);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,align);
   ObjectSetInteger(0,name,OBJPROP_COLOR,ink);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   Keep(signalNames,name);
}

// Prior move plus a response whose wicks push with the old trend while bodies move against it.
// Returns +1 (Buy watch after a decline), -1 (Sell watch after a rally) or 0, with frozen levels.
int Candidate(const double &open[],const double &high[],const double &low[],const double &close[],
              const int i,const double unit,double &level,double &stop)
{
   const int base=i-span;
   double travel=0;
   for(int k=0;k<MoveBars;k++) travel+=MathAbs(close[base-k]-close[base-k-1]);
   const double drift=close[base]-close[base-MoveBars];
   const double minDrift=MathMax(2.0*unit,0.25*travel);
   double upProbe=0, downProbe=0, response=0;
   double bodyHigh=-DBL_MAX, bodyLow=DBL_MAX, wickHigh=-DBL_MAX, wickLow=DBL_MAX;
   for(int j=base+1;j<=i;j++)
   {
      upProbe+=high[j]-open[j];
      downProbe+=open[j]-low[j];
      response+=close[j]-open[j];
      bodyHigh=MathMax(bodyHigh,MathMax(open[j],close[j]));
      bodyLow=MathMin(bodyLow,MathMin(open[j],close[j]));
      wickHigh=MathMax(wickHigh,high[j]);
      wickLow=MathMin(wickLow,low[j]);
   }
   int side=0;
   if(drift<=-minDrift && downProbe>=MathMax(2.0*unit,1.10*upProbe) && response>=0.28*unit) side=1;
   else if(drift>=minDrift && upProbe>=MathMax(2.0*unit,1.10*downProbe) && response<=-0.28*unit) side=-1;
   if(side==0) return 0;
   level=side==1?bodyHigh+0.08*unit:bodyLow-0.08*unit;
   stop=side==1?wickLow:wickHigh;
   const double width=side*(level-stop);
   return width>=0.65*unit && width<=4.0*unit?side:0;
}

int OnInit()
{
   span=MathMax(4,MathMin(16,ResponseBars));
   window=MathMax(2,MathMin(24,ConfirmationWindow));
   SetIndexBuffer(0,Trigger,INDICATOR_DATA); SetIndexBuffer(1,TriggerColor,INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2,Guard,INDICATOR_DATA); SetIndexBuffer(3,GuardColor,INDICATOR_COLOR_INDEX);
   SetIndexBuffer(4,Buy,INDICATOR_DATA); SetIndexBuffer(5,Sell,INDICATOR_DATA);
   SetIndexBuffer(6,SignalEvent,INDICATOR_DATA); SetIndexBuffer(7,Lag,INDICATOR_DATA);
   SetIndexBuffer(8,Atr,INDICATOR_CALCULATIONS);
   Plot(0,"Closing trigger",DRAW_COLOR_LINE,2);
   Plot(1,"Closing invalidation",DRAW_COLOR_LINE,1);
   PlotIndexSetInteger(1,PLOT_LINE_STYLE,STYLE_DOT);
   for(int p=0;p<2;p++)
   {
      PlotIndexSetInteger(p,PLOT_COLOR_INDEXES,2);
      PlotIndexSetInteger(p,PLOT_LINE_COLOR,0,BuyWatchColor);
      PlotIndexSetInteger(p,PLOT_LINE_COLOR,1,SellWatchColor);
   }
   Plot(2,"Buy",DRAW_ARROW,1,233); PlotIndexSetInteger(2,PLOT_LINE_COLOR,BuyColor);
   Plot(3,"Sell",DRAW_ARROW,1,234); PlotIndexSetInteger(3,PLOT_LINE_COLOR,SellColor);
   Plot(4,"Signal event",DRAW_NONE); Plot(5,"Bars to confirmation",DRAW_NONE);
#ifdef COMMUNITY_EDITION
   IndicatorSetString(INDICATOR_SHORTNAME,"Auction Response Map [Harmony Algo]");
#else
   IndicatorSetString(INDICATOR_SHORTNAME,"Auction Response Map");
#endif
   IndicatorSetInteger(INDICATOR_DIGITS,_Digits);
   prefix="ARM_"+IntegerToString(ChartID())+"_"+IntegerToString((long)GetMicrosecondCount())+"_";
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

void Show(const int i,const int side)
{
   Trigger[i]=side!=0?trigger:EMPTY_VALUE;
   Guard[i]=side!=0?guard:EMPTY_VALUE;
   TriggerColor[i]=GuardColor[i]=side>0?0:1;
}

int OnCalculate(const int total,const int previous,const datetime &time[],const double &open[],
                const double &high[],const double &low[],const double &close[],const long &ticks[],
                const long &volume[],const int &spread[])
{
   if(total<2) return 0;
   ArraySetAsSeries(time,false); ArraySetAsSeries(open,false); ArraySetAsSeries(high,false);
   ArraySetAsSeries(low,false); ArraySetAsSeries(close,false);
   const int latest=total-2;
   const bool newBar=lastOpen>0 && time[total-1]>lastOpen;
   if(previous==total && !newBar && lastOpen==time[total-1]) return total;
   const bool notify=previous>0 && newBar && time[latest]==lastOpen;
   const bool reset=previous==0 || processed<0 || processed>=total-1 || (previous==total&&newBar);
   lastOpen=time[total-1];
   if(reset)
   {
      ObjectsDeleteAll(0,prefix+"signal_");
      ArrayResize(signalNames,0);
      direction=0; armedAt=0; lastSignal=-SignalGap; previousVisible=0; buys=sells=0;
      processed=-1;
   }
   const int warmup=MoveBars+span;
   for(int i=processed+1;i<=latest;i++)
   {
      const double tr=i==0?high[i]-low[i]:
         MathMax(high[i]-low[i],MathMax(MathAbs(high[i]-close[i-1]),MathAbs(low[i]-close[i-1])));
      if(i==0) Atr[i]=tr;
      else if(i<AtrLength-1) Atr[i]=Atr[i-1]+tr;
      else if(i==AtrLength-1) Atr[i]=(Atr[i-1]+tr)/AtrLength;
      else Atr[i]=Atr[i-1]+(tr-Atr[i-1])/AtrLength;

      int visible=direction;
      int event=0;
      Lag[i]=EMPTY_VALUE;
      Show(i,visible);
      if(direction!=0)
      {
         const double advance=direction*(close[i]-trigger);
         const bool failed=direction*(close[i]-guard)<0 || advance>0.85*scale;
         if(!failed && advance>=0)
         {
            event=direction;
            Lag[i]=i-armedAt;
            lastSignal=i;
         }
         if(failed || event!=0 || i-armedAt>=window) direction=0;
      }
      else if(previousVisible==0 && i-lastSignal>=SignalGap && i>=warmup && i-span>=AtrLength-1)
      {
         const double unit=Atr[i-span];
         double level=0, stop=0;
         const int side=unit>0?Candidate(open,high,low,close,i,unit,level,stop):0;
         if(side!=0)
         {
            direction=side; armedAt=i; scale=unit; trigger=level; guard=stop;
            visible=side;
            Show(i,side);
         }
      }
      previousVisible=visible;
      if(event!=0)
      {
         const double unit=Atr[i-1];
         if(event==1) buys++; else sells++;
         Text(time[i],event==1?low[i]-0.45*unit:high[i]+0.45*unit,event==1?"Buy":"Sell",
              event==1?BuyColor:SellColor,event==1?ANCHOR_UPPER:ANCHOR_LOWER);
         if(notify && i==latest)
         {
            const string message="Auction Response "+(event==1?"Buy":"Sell")+" | "+_Symbol+" | "+
                                 EnumToString(_Period)+" | "+DoubleToString(close[i],_Digits);
            if(EnablePopupAlerts) Alert(message);
            if(EnablePushAlerts) SendNotification(message);
         }
      }
      Buy[i]=event==1?low[i]-0.2*Atr[i-1]:EMPTY_VALUE;
      Sell[i]=event==-1?high[i]+0.2*Atr[i-1]:EMPTY_VALUE;
      SignalEvent[i]=event;
   }
   processed=latest;
   Show(total-1,direction);
   Buy[total-1]=Sell[total-1]=Lag[total-1]=EMPTY_VALUE;
   SignalEvent[total-1]=0;
   Panel();
   return total;
}
