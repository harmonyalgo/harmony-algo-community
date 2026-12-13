// Trend Relay Map Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Trend continuation: three closing-price blocks must step in one direction, then one close through a frozen trigger confirms Buy or Sell. Closed-bar signals."
#property indicator_chart_window
#property indicator_buffers 9
#property indicator_plots 6
#define COMMUNITY_EDITION

input int BarsPerBlock = 8;        // Bars per block (6-24)
input int ConfirmationWindow = 8;  // Confirmation window (2-24)
input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int AtrLength = 21;
const double MedianStepATR = 0.40;
const double TriggerOffsetATR = 0.10;
const double MaxOvershootATR = 0.90;
const int SignalGap = 12;
const int MaxDrawings = 200;
const color BuyColor = C'1,130,8';
const color SellColor = C'209,34,8';
const color RiseColor = C'40,168,119';
const color FallColor = C'235,117,92';
const color BrandColor = C'147,151,159';

double Trigger[], TriggerInk[], Guard[], GuardInk[], Buy[], Sell[], SignalEvent[], Lag[], Atr[];
int direction, armedAt, lastSignal, shownLast, buys, sells, processed;
double trigger, guard, frozenUnit;
datetime lastOpen;
string prefix, signalNames[];

void Plot(const int index, const string caption, const ENUM_DRAW_TYPE style, const color ink, const int width=1, const int glyph=0)
{
   PlotIndexSetString(index,PLOT_LABEL,caption);
   PlotIndexSetInteger(index,PLOT_DRAW_TYPE,style);
   PlotIndexSetInteger(index,PLOT_LINE_COLOR,ink);
   PlotIndexSetInteger(index,PLOT_LINE_WIDTH,width);
   PlotIndexSetDouble(index,PLOT_EMPTY_VALUE,EMPTY_VALUE);
   if(style==DRAW_ARROW) PlotIndexSetInteger(index,PLOT_ARROW,glyph);
}

void Inks(const int index, const color rise, const color fall)
{
   PlotIndexSetInteger(index,PLOT_COLOR_INDEXES,2);
   PlotIndexSetInteger(index,PLOT_LINE_COLOR,0,rise);
   PlotIndexSetInteger(index,PLOT_LINE_COLOR,1,fall);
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
   const string state=direction==1?"Buy watch | close above trigger confirms":
                      direction==-1?"Sell watch | close below trigger confirms":
                      "Waiting for a three-block relay";
   Label("state",state,right,top,10,direction==1?RiseColor:direction==-1?FallColor:textInk,ANCHOR_RIGHT);
   Label("record","Signals on loaded history: "+IntegerToString(buys)+" Buy | "+IntegerToString(sells)+" Sell",
         right,top+25,9,textInk,ANCHOR_RIGHT);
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

// Linear interpolation between the two nearest ranks, as in Pine's ta.percentile_linear_interpolation.
double Percentile(const double &close[],const int last,const double percent)
{
   double values[];
   ArrayResize(values,BarsPerBlock);
   for(int k=0;k<BarsPerBlock;k++) values[k]=close[last-k];
   ArraySort(values);
   const double rank=percent/100.0*(BarsPerBlock-1);
   const int below=(int)MathFloor(rank);
   if(below>=BarsPerBlock-1) return values[BarsPerBlock-1];
   return values[below]+(values[below+1]-values[below])*(rank-below);
}

bool Ordered(const double newest,const double prior,const double oldest,const int side,const double gap)
{
   return side*(newest-prior)>gap && side*(prior-oldest)>gap;
}

int Candidate(const double &close[],const int i,const double unit)
{
   const int a=i-1;
   double lower[3], middle[3], upper[3];
   for(int k=0;k<3;k++)
   {
      lower[k]=Percentile(close,a-k*BarsPerBlock,25);
      middle[k]=Percentile(close,a-k*BarsPerBlock,50);
      upper[k]=Percentile(close,a-k*BarsPerBlock,75);
   }
   double best=close[a], worst=close[a];
   for(int k=1;k<BarsPerBlock;k++) { best=MathMax(best,close[a-k]); worst=MathMin(worst,close[a-k]); }
   for(int side=1;side>=-1;side-=2)
   {
      if(!Ordered(lower[0],lower[1],lower[2],side,0) || !Ordered(upper[0],upper[1],upper[2],side,0) ||
         !Ordered(middle[0],middle[1],middle[2],side,MedianStepATR*unit)) continue;
      const double extreme=side==1?best:worst;
      if(side*(close[i]-middle[0])>=0 && side*(extreme-close[i])>=0)
      {
         trigger=extreme+side*TriggerOffsetATR*unit;
         guard=middle[0];
         return side;
      }
   }
   return 0;
}

int OnInit()
{
   if(BarsPerBlock<6 || BarsPerBlock>24 || ConfirmationWindow<2 || ConfirmationWindow>24)
      return INIT_PARAMETERS_INCORRECT;
   SetIndexBuffer(0,Trigger,INDICATOR_DATA); SetIndexBuffer(1,TriggerInk,INDICATOR_COLOR_INDEX);
   SetIndexBuffer(2,Guard,INDICATOR_DATA); SetIndexBuffer(3,GuardInk,INDICATOR_COLOR_INDEX);
   SetIndexBuffer(4,Buy,INDICATOR_DATA); SetIndexBuffer(5,Sell,INDICATOR_DATA);
   SetIndexBuffer(6,SignalEvent,INDICATOR_DATA); SetIndexBuffer(7,Lag,INDICATOR_DATA);
   SetIndexBuffer(8,Atr,INDICATOR_CALCULATIONS);
   Plot(0,"Closing trigger",DRAW_COLOR_LINE,RiseColor,2); Inks(0,RiseColor,FallColor);
   Plot(1,"Closing guard",DRAW_COLOR_LINE,RiseColor,1); Inks(1,C'97,140,122',C'170,107,94');
   PlotIndexSetInteger(1,PLOT_LINE_STYLE,STYLE_DOT);
   Plot(2,"Buy",DRAW_ARROW,BuyColor,1,233); Plot(3,"Sell",DRAW_ARROW,SellColor,1,234);
   Plot(4,"Signal event",DRAW_NONE,clrNONE); Plot(5,"Bars to confirmation",DRAW_NONE,clrNONE);
#ifdef COMMUNITY_EDITION
   IndicatorSetString(INDICATOR_SHORTNAME,"Trend Relay Map [Harmony Algo]");
#else
   IndicatorSetString(INDICATOR_SHORTNAME,"Trend Relay Map");
#endif
   IndicatorSetInteger(INDICATOR_DIGITS,_Digits);
   prefix="TRM_"+IntegerToString(ChartID())+"_"+IntegerToString((long)GetMicrosecondCount())+"_";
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

void Show(const int i,const int shown)
{
   Trigger[i]=shown!=0?trigger:EMPTY_VALUE;
   Guard[i]=shown!=0?guard:EMPTY_VALUE;
   TriggerInk[i]=GuardInk[i]=shown>0?0:1;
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
      ObjectsDeleteAll(0,prefix+"signal_");
      ArrayResize(signalNames,0);
      direction=0; armedAt=0; lastSignal=-SignalGap; shownLast=0; buys=sells=0;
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

      int shown=direction, event=0;
      Lag[i]=EMPTY_VALUE;
      if(direction!=0)
      {
         const double advance=direction*(close[i]-trigger);
         const bool failure=direction*(close[i]-guard)<0 || advance>MaxOvershootATR*frozenUnit;
         if(!failure && advance>=0)
         {
            event=direction;
            Lag[i]=i-armedAt;
            lastSignal=i;
         }
         if(failure || event!=0 || i-armedAt>=ConfirmationWindow)
            direction=0;
      }
      else if(shownLast==0 && i-lastSignal>=SignalGap && i>=AtrLength && i>=3*BarsPerBlock && Atr[i-1]>0)
      {
         const double unit=Atr[i-1];
         const int side=Candidate(close,i,unit);
         if(side!=0)
         {
            direction=side; armedAt=i; frozenUnit=unit;
            shown=side;
         }
      }
      Show(i,shown);
      shownLast=shown;
      if(event!=0)
      {
         const double unit=Atr[i-1];
         if(event==1) buys++; else sells++;
         Text(time[i],event==1?low[i]-0.45*unit:high[i]+0.45*unit,event==1?"Buy":"Sell",
              event==1?BuyColor:SellColor,event==1?ANCHOR_UPPER:ANCHOR_LOWER);
         if(notify && i==latest)
         {
            const string message="Trend Relay "+(event==1?"Buy":"Sell")+" | "+_Symbol+" | "+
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
