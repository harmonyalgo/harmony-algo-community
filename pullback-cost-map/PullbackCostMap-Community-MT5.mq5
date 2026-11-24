// Pullback Cost Map Community | Harmony Algo | harmonyalgo.com
// Copyright (c) 2026 Harmony Algo. Mozilla Public License 2.0.
#property copyright "Harmony Algo"
#property link "https://harmonyalgo.com"
#property description "Volume-weighted impulse and pullback structure. Closed-bar continuation signals."
#property indicator_chart_window
#property indicator_buffers 11
#property indicator_plots 10
#define COMMUNITY_EDITION

input int BreakoutLookback = 24;
input double PullbackDepthATR = 0.75;
input bool ShowSetupPanel = true;
input bool UseRealVolume = false;
input bool EnablePopupAlerts = false;
input bool EnablePushAlerts = false;

const int AtrLength = 21;
const color BuyColor = C'1,130,8';
const color SellColor = C'209,34,8';
const color ImpulseColor = C'52,152,219';
const color PullbackColor = C'245,173,69';

double Impulse[], Pullback[], Threshold[], Guard[], Buy[], Sell[], Invalidated[];
double PhaseOutput[], EntryEvent[], Delay[], Atr[];
int phase, side, anchor, peak, lastEnd, processed;
double scale, impulseGuard, peakClose, impulsePV, impulseV, peakPV, peakV;
double adverseExtreme, frozenGuard, frozenCost, trigger;
bool adverseKnown, costReclaimed, triggerKnown, panelVolumeValid;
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

void Panel(const int i,const bool valid)
{
   const int width=(int)ChartGetInteger(0,CHART_WIDTH_IN_PIXELS,0);
   const int height=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS,0);
#ifdef COMMUNITY_EDITION
   Label("brand","Harmony Algo",width/2,height/2-11,13,C'147,151,159');
   Label("site","Explore premium indicators at harmonyalgo.com",width/2,height/2+11,9,C'147,151,159');
#endif
   if(!ShowSetupPanel) return;
   int top=26;
   const int right=width-105;
#ifdef COMMUNITY_EDITION
   Label("panel_brand","Harmony Algo  |  harmonyalgo.com",right,top,9,C'147,151,159',ANCHOR_RIGHT);
   top+=25;
#endif
   const color textInk=(color)ChartGetInteger(0,CHART_COLOR_FOREGROUND);
   const string state=!valid?"No volume":phase==0?"Waiting for impulse":phase==1?"Impulse active":
                      phase==2?(costReclaimed?"Cost reclaimed":"Pullback active"):"Entry confirmed";
   Label("state",state+(phase==0?"":side==1?"  LONG":"  SHORT"),right,top,10,textInk,ANCHOR_RIGHT);
   Label("impulse","Impulse VWAP  "+(i>=0 && Impulse[i]!=EMPTY_VALUE?DoubleToString(Impulse[i],_Digits):"-"),
         right,top+25,9,ImpulseColor,ANCHOR_RIGHT);
   Label("pullback","Pullback VWAP  "+(i>=0 && Pullback[i]!=EMPTY_VALUE?DoubleToString(Pullback[i],_Digits):"-"),
         right,top+50,9,PullbackColor,ANCHOR_RIGHT);
}

void SignalLabel(const datetime when,const double price,const bool isBuy)
{
   const string name=prefix+"signal_"+IntegerToString((long)when);
   ObjectCreate(0,name,OBJ_TEXT,0,when,price);
   ObjectSetString(0,name,OBJPROP_TEXT,isBuy?"Buy":"Sell");
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,9);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,isBuy?ANCHOR_UPPER:ANCHOR_LOWER);
   ObjectSetInteger(0,name,OBJPROP_COLOR,isBuy?BuyColor:SellColor);
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
   int n=ArraySize(signalNames);
   if(n==350)
   {
      ObjectDelete(0,signalNames[0]);
      for(int j=1;j<n;j++) signalNames[j-1]=signalNames[j];
      n--;
   }
   ArrayResize(signalNames,n+1);
   signalNames[n]=name;
}

int OnInit()
{
   if(BreakoutLookback<12 || BreakoutLookback>80 || PullbackDepthATR<0.3 || PullbackDepthATR>2.5)
      return INIT_PARAMETERS_INCORRECT;
   SetIndexBuffer(0,Impulse,INDICATOR_DATA); SetIndexBuffer(1,Pullback,INDICATOR_DATA);
   SetIndexBuffer(2,Threshold,INDICATOR_DATA); SetIndexBuffer(3,Guard,INDICATOR_DATA);
   SetIndexBuffer(4,Buy,INDICATOR_DATA); SetIndexBuffer(5,Sell,INDICATOR_DATA);
   SetIndexBuffer(6,Invalidated,INDICATOR_DATA); SetIndexBuffer(7,PhaseOutput,INDICATOR_DATA);
   SetIndexBuffer(8,EntryEvent,INDICATOR_DATA); SetIndexBuffer(9,Delay,INDICATOR_DATA);
   SetIndexBuffer(10,Atr,INDICATOR_CALCULATIONS);
   Plot(0,"Impulse VWAP",DRAW_LINE,ImpulseColor,2);
   Plot(1,"Pullback VWAP",DRAW_LINE,PullbackColor,2);
   Plot(2,"Entry threshold",DRAW_LINE,C'166,169,189');
   Plot(3,"Frozen invalidation",DRAW_LINE,C'126,152,135',2);
   Plot(4,"Buy",DRAW_ARROW,BuyColor,1,233); Plot(5,"Sell",DRAW_ARROW,SellColor,1,234);
   Plot(6,"Closing invalidation",DRAW_ARROW,C'141,147,167',1,251);
   Plot(7,"Setup phase",DRAW_NONE,clrNONE); Plot(8,"Entry event",DRAW_NONE,clrNONE);
   Plot(9,"Bars since impulse peak",DRAW_NONE,clrNONE);
   IndicatorSetString(INDICATOR_SHORTNAME,"Pullback Cost Map [Harmony Algo]");
   IndicatorSetInteger(INDICATOR_DIGITS,_Digits);
   prefix="PCM_"+IntegerToString(ChartID())+"_"+IntegerToString((long)GetMicrosecondCount())+"_";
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
      Panel(processed,panelVolumeValid);
}

int OnCalculate(const int total,const int previous,const datetime &time[],const double &open[],
                const double &high[],const double &low[],const double &close[],const long &ticks[],
                const long &volume[],const int &spread[])
{
   if(total<2) return 0;
   ArraySetAsSeries(time,false); ArraySetAsSeries(high,false); ArraySetAsSeries(low,false);
   ArraySetAsSeries(close,false); ArraySetAsSeries(ticks,false); ArraySetAsSeries(volume,false);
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
      phase=0; side=0; lastEnd=processed=-1;
   }
   for(int i=processed+1;i<=latest;i++)
   {
      const double tr=i==0?high[i]-low[i]:
         MathMax(high[i]-low[i],MathMax(MathAbs(high[i]-close[i-1]),MathAbs(low[i]-close[i-1])));
      if(i==0) Atr[i]=tr;
      else if(i<AtrLength-1) Atr[i]=Atr[i-1]+tr;
      else if(i==AtrLength-1) Atr[i]=(Atr[i-1]+tr)/AtrLength;
      else Atr[i]=Atr[i-1]+(tr-Atr[i-1])/AtrLength;

      const double weight=(double)(UseRealVolume?volume[i]:ticks[i]);
      const double pv=(high[i]+low[i]+close[i])/3.0*weight;
      bool lost=false;
      int event=0;
      if(weight<=0)
      {
         if(phase) lastEnd=i;
         phase=0;
      }
      else if(phase==0)
      {
         if(i>=BreakoutLookback && i>=AtrLength && Atr[i-1]>0 && (lastEnd<0 || i-lastEnd>5))
         {
            const double unit=Atr[i-1];
            double highRef=high[i-1], lowRef=low[i-1];
            for(int j=i-2;j>=i-BreakoutLookback;j--)
            {
               highRef=MathMax(highRef,high[j]);
               lowRef=MathMin(lowRef,low[j]);
            }
            const bool up=close[i]>highRef+0.1*unit && close[i]-close[i-6]>=1.35*unit;
            const bool down=close[i]<lowRef-0.1*unit && close[i-6]-close[i]>=1.35*unit;
            if(up||down)
            {
               phase=1; side=up?1:-1; anchor=peak=i; scale=unit;
               impulseGuard=up?low[i]:-high[i]; peakClose=side*close[i];
               impulsePV=peakPV=pv; impulseV=peakV=weight;
               adverseKnown=costReclaimed=triggerKnown=false;
            }
         }
      }
      else
      {
         impulsePV+=pv; impulseV+=weight;
         const double signedClose=side*close[i];
         const double adverse=side==1?low[i]:-high[i];
         lost=phase==3 && signedClose<=side*frozenGuard;
         if(lost || i-anchor>65 || (phase<3 && signedClose<impulseGuard-0.1*scale))
         {
            phase=0; lastEnd=i;
         }
         else if(phase==1)
         {
            if(signedClose>=peakClose)
            {
               peak=i; peakClose=signedClose; peakPV=impulsePV; peakV=impulseV; adverseKnown=false;
            }
            else
            {
               adverseExtreme=adverseKnown?MathMin(adverseExtreme,adverse):adverse;
               adverseKnown=true;
               if(i-peak>=2 && peakClose-signedClose>=PullbackDepthATR*scale) phase=2;
            }
         }
         else if(phase==2)
         {
            adverseExtreme=MathMin(adverseExtreme,adverse);
            if(i-peak>18)
            {
               phase=0; lastEnd=i;
            }
            else
            {
               const double correction=(impulsePV-peakPV)/(impulseV-peakV);
               double structure=side==1?high[i-1]:-low[i-1];
               for(int j=i-2;j>=i-3;j--)
                  structure=MathMax(structure,side==1?high[j]:-low[j]);
               const double decision=MathMax(structure,side*correction);
               const double guard=adverseExtreme-0.08*scale;
               trigger=side*decision; triggerKnown=true;
               costReclaimed=signedClose>side*correction;
               if(signedClose>decision+0.04*scale && signedClose-decision<=0.9*scale &&
                  signedClose-guard<=2.8*scale)
               {
                  phase=3; frozenCost=correction; frozenGuard=side*guard; event=side;
                  SignalLabel(time[i],side==1?low[i]-0.33*scale:high[i]+0.33*scale,side==1);
               }
            }
         }
      }
      Impulse[i]=phase?impulsePV/impulseV:EMPTY_VALUE;
      Pullback[i]=phase==3?frozenCost:phase==2?(impulsePV-peakPV)/(impulseV-peakV):EMPTY_VALUE;
      Threshold[i]=phase>=2&&triggerKnown?trigger:EMPTY_VALUE;
      Guard[i]=(phase==3||lost)?frozenGuard:EMPTY_VALUE;
      Buy[i]=event==1?low[i]-0.16*scale:EMPTY_VALUE;
      Sell[i]=event==-1?high[i]+0.16*scale:EMPTY_VALUE;
      Invalidated[i]=lost?frozenGuard:EMPTY_VALUE;
      PhaseOutput[i]=phase; EntryEvent[i]=event; Delay[i]=event?i-peak:0;
      if(notify && i==latest && (event!=0 || lost))
      {
         const string signal=lost?"Closing invalidation":event==1?"Buy":"Sell";
         const string message="Pullback Cost Map "+signal+" | "+_Symbol+" "+EnumToString(_Period)+
                              " | close "+DoubleToString(close[i],_Digits);
         if(EnablePopupAlerts) Alert(message);
         if(EnablePushAlerts) SendNotification(message);
      }
   }
   processed=latest;
   Impulse[total-1]=Pullback[total-1]=Threshold[total-1]=Guard[total-1]=EMPTY_VALUE;
   Buy[total-1]=Sell[total-1]=Invalidated[total-1]=EMPTY_VALUE;
   PhaseOutput[total-1]=phase; EntryEvent[total-1]=Delay[total-1]=0;
   panelVolumeValid=(UseRealVolume?volume[latest]:ticks[latest])>0;
   Panel(latest,panelVolumeValid);
   return total;
}
