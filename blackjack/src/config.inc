; ============================================================
; config.inc - 調整用の設定数値
;
; constants.inc の末尾からのみ include される（単体では読まない）。
; ============================================================

; ============================================================
; 画面レイアウト
; ============================================================
; 背景ページは $2000 側を固定スクロール(0,0)で使う。
PPUCTRL_BG_PAGE = PPUCTRL_NMI_ON   ; NTビット=00で $2000 側

; 処理落ち表示(lag_disp_update)。LAG_COLから "LAG " + 16進2桁を書く。
LAG_ROW = 0
LAG_COL = 26

; ============================================================
; サウンド設定 (shooter基準: BGM音量12 / SFX音量15)
BGM_VOL = 12
SFX_VOL = 15
SND_CTRL_BGM1 = SND1_CTRL_BASE | BGM_VOL
SND_CTRL_BGM2 = SND2_CTRL_BASE | BGM_VOL
SND_CTRL_SFX  = SND2_CTRL_BASE | SFX_VOL
BGM_NOTE_TICKS = 10
SFX_NOTE_TICKS = 4
