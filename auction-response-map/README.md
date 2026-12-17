# Auction Response Map [Harmony Algo]

Auction Response Map is a price action reversal signal indicator that marks Buy or Sell on the closed bar when a strong move meets candles whose wicks still push with the old trend while their bodies move against it. It draws a closing trigger and a closing invalidation line, so you can see which close would confirm the reversal and which close would cancel it.

The script first needs a clear prior move: over 24 bars, net closing displacement of at least 2 × ATR(21) and at least 25% of the close-to-close path. The next 6 response bars must probe toward the old trend (wick excursions from each open) at least 1.10 times the opposite probes and at least 2 ATR, while their bodies add up to at least 0.28 ATR in the new direction. The trigger freezes at the body extreme plus 0.08 ATR, the invalidation at the opposite wick extreme; their distance must be 0.65 to 4 ATR. A close through the trigger within 8 bars confirms the signal. A close beyond the invalidation line or an overshoot of more than 0.85 ATR cancels the watch. Signals are at least 12 bars apart.

## TradingView

Open the [public TradingView script](https://www.tradingview.com/script/1hCeom4D-Auction-Response-Map-Harmony-Algo/) or paste the Community Pine or TXT file into Pine Editor and add it to the chart. Use standard candles. Set the "Auction Response Buy" and "Auction Response Sell" alerts to trigger once per bar close.

## MetaTrader 5

In MT5, choose File → Open Data Folder. Copy the EX5 into MQL5/Indicators, refresh Navigator, and attach the indicator. Use the MQ5 if you want to inspect or compile the source in MetaEditor. Popup and push alerts are optional and off by default. Push requires terminal notifications to be configured.

MetaEditor compiled the Community build with zero errors and warnings. On EURUSD H1, GBPUSD H4 and USDJPY D1 cached MT5 history, every closed-bar signal and every watch start matched an independent recomputation of the Pine logic, and the open bar emitted no signal. Popup and push delivery were not tested. Different feeds, bar history and sessions can change signals. Signals are deliberately rare, gaps can jump across the trigger or invalidation level, and a reversal can still fail. No prediction or return is guaranteed.

![MT5 Community on EURUSD H1](AuctionResponseMap-MT5-EURUSD-H1.png)

Community source includes editable Harmony Algo branding. See [LICENSE.md](LICENSE.md). Explore premium TradingView indicators at [Harmony Algo](https://harmonyalgo.com).
