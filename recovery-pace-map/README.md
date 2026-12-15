# Recovery Pace Map [Harmony Algo]

Recovery Pace Map is a reversal signal indicator that marks Buy or Sell on the closed bar when price wins back half of a strong move fast enough. It needs a 24-bar closing move of at least 2 × ATR(21) that is at least 35% of the close-to-close path and ends at a fresh closing extreme.

The halfway close of that move freezes as the decision level. The recovery gets as many bars as the move needed to travel from the halfway level to the extreme (3 to 12). A Buy (after a decline) or Sell (after a rally) needs two consecutive closes beyond the halfway level plus 0.05 ATR within that budget. A close through the invalidation line (0.15 ATR beyond the setup close) or the end of the budget cancels the watch. Signals are at least 12 bars apart.

## TradingView

Open the [public TradingView script](https://www.tradingview.com/script/AjWtPUsm-Recovery-Pace-Map-Harmony-Algo/) or paste the Community Pine or TXT file into Pine Editor and add it to the chart. Use standard candles. Set the "Recovery Pace Buy" and "Recovery Pace Sell" alerts to trigger once per bar close.

## MetaTrader 5

In MT5, choose File → Open Data Folder. Copy the EX5 into MQL5/Indicators, refresh Navigator, and attach the indicator. Use the MQ5 if you want to inspect or compile the source in MetaEditor. Popup and push alerts are optional and off by default. Push requires terminal notifications to be configured.

MetaEditor compiled the Community build with zero errors and warnings. On EURUSD H1, GBPUSD H4 and USDJPY D1 cached MT5 history, every closed-bar signal and every watch start matched an independent recomputation of the Pine logic, and the open bar emitted no signal. Popup and push delivery were not tested. Different feeds, bar history and sessions can change signals. Signals are deliberately rare, gaps can jump across the halfway or invalidation level, and a reversal can still fail. No prediction or return is guaranteed.

![MT5 Community on USDJPY D1](RecoveryPaceMap-MT5-USDJPY-D1.png)

Community source includes editable Harmony Algo branding. See [LICENSE.md](LICENSE.md). Explore premium TradingView indicators at [Harmony Algo](https://harmonyalgo.com).
