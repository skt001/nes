; ============================================================
; config.inc - 調整用の設定数値 (STAR VECTOR)
; ============================================================

; ---- 画面レイアウト ----
PPUCTRL_BG_PAGE = PPUCTRL_NMI_ON   ; NTビット=00で $2000 側

; 処理落ち表示(lag_disp_update)。LAG_COLから "LAG " + 16進2桁を書く。
LAG_ROW = 0
LAG_COL = 26

; HUD 区切り行(行1)と Sprite 0 アンカー
HUD_DIV_ROW = 1
SPR0_X      = 0
SPR0_Y      = 7          ; 表示位置Y=8..15、'_'の横線が走査線14でBGと100%重複
SPR0_TILE   = '_'

; ---- プレイヤー移動範囲 (8x8スプライトがプレイフィールド内に収まる範囲) ----
; プレイフィールドは Y=16..239 (HUDはY=0..15)
PLAYER_START_X  = 124
PLAYER_START_Y  = 196
PLAYER_MIN_X    = 0
PLAYER_MAX_X    = 248
PLAYER_MIN_Y    = 16
PLAYER_MAX_Y    = 231
PLAYER_SPEED    = 2
PLAYER_TILE     = 'A'
PLAYER_FIRE_CD  = 6      ; オート連射間隔(フレーム)
PLAYER_INVULN   = 110    ; 被弾後の無敵時間(フレーム)

; ---- 初期リソース・コンフィグ ----
START_LIVES     = 3
MIN_START_LIVES = 1
MAX_START_LIVES = 9
MAX_LIVES       = 9
START_BOMBS     = 2
MIN_START_BOMBS = 0
MAX_START_BOMBS = 5
MAX_BOMBS       = 5
START_POWER     = 1
MAX_POWER       = 3

; ---- プールサイズ (OAMスロット上限と整合) ----
MAX_PBULLETS   = 12
MAX_ENEMIES    = 8
MAX_EBULLETS   = 16
MAX_EXPLOSIONS = 8
MAX_ITEMS      = 4

; ---- OAM スロット割り当て (合計64枚) ----
; 0: Sprite 0
; 1-3: プレイヤー(本体+噴射+ウィング)
; 4-15: 自機弾(12)
; 16-23: 敵(8)
; 24-31: ボス(最大8)
; 32-47: 敵弾(16)
; 48-55: 爆発(8)
; 56-59: アイテム(4)

; ---- サウンド (音量とテンポ既定) ----
BGM_VOL = 12
SFX_VOL = 15
SND_CTRL_BGM1 = SND1_CTRL_BASE | BGM_VOL
SND_CTRL_BGM2 = SND2_CTRL_BASE | BGM_VOL
SND_CTRL_SFX  = SND2_CTRL_BASE | SFX_VOL

BGM_NOTE_TICKS = 10
SFX_NOTE_TICKS = 4
