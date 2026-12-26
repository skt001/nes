; ============================================================
; config.inc - 調整用の設定数値
; ============================================================

; ---- 画面レイアウト ----
PPUCTRL_BG_PAGE = PPUCTRL_NMI_ON

LAG_ROW = 0
LAG_COL = 26

; ---- プレイフィールド境界 (ピクセル座標) ----
WALL_LEFT_X  = 16
WALL_RIGHT_X = 240
WALL_TOP_Y   = 24

; ---- ブロック領域 ----
BRICK_COLS      = 12
BRICK_ROWS      = 8
BRICK_COUNT_MAX = 96
BRICK_NT_ROW    = 4
BRICK_NT_COL    = 4
BRICK_MIN_X     = 32
BRICK_MAX_X     = 224
BRICK_MIN_Y     = 32
BRICK_MAX_Y     = 96

; ---- パドル ----
PADDLE_Y            = 208
PADDLE_OAM_Y        = 207
PADDLE_NORMAL_W     = 32
PADDLE_WIDE_W       = 48
PADDLE_NORMAL_TILES = 4
PADDLE_WIDE_TILES   = 6
PADDLE_MIN_X        = 16
PADDLE_NORMAL_MAX_X = 208
PADDLE_WIDE_MAX_X   = 192
PADDLE_START_X      = 112
PADDLE_SPEED        = 3

; ---- ボール ----
BALL_MIN_X  = 16
BALL_MAX_X  = 232
BALL_MIN_Y  = 24
BALL_KILL_Y = 228
BALL_TILE   = 'o'

; ---- ゲームルール ----
START_LIVES = 3
MAX_LIVES   = 5
MAX_COMBO   = 8
NUM_STAGES  = 4
WIDE_TICKS  = 150           ; 4フレームごとに1減る (約10秒)
PWR_SPEED   = 1             ; パワーアップ落下速度(px/frame)
PWR_DROP_RATE = 76          ; ブロック破壊時の落下確率 (~30% / 256)
SPARK_FRAMES  = 5

; ---- サウンド ----
BGM_VOL = 10
SFX_VOL = 15
SND_CTRL_BGM1 = SND1_CTRL_BASE | BGM_VOL
SND_CTRL_BGM2 = SND2_CTRL_BASE | BGM_VOL
SND_CTRL_SFX  = SND2_CTRL_BASE | SFX_VOL

BGM_NOTE_TICKS = 10
SFX_NOTE_TICKS = 3

; ---- DTMF (テンプレート互換) ----
DTMF_VOL_LOW   = 15
DTMF_VOL_HIGH  = 15
DTMF_CTRL_LOW  = DTMF_CTRL_BASE | DTMF_VOL_LOW
DTMF_CTRL_HIGH = DTMF_CTRL_BASE | DTMF_VOL_HIGH
DTMF_TONE_FRAMES = 5
DTMF_GAP_FRAMES  = 5
DTMF_REST_FRAMES = 30

; ---- モールス (テンプレート互換) ----
MORSE_VOL  = 15
MORSE_CTRL = MORSE_CTRL_BASE | MORSE_VOL
MORSE_TIMER_LO = 159
MORSE_UNIT_FRAMES = 6

; ---- VRAM転送キュー ----
VRAM_QUEUE_MAX = 24
