; ============================================================
; constants.inc - ハードウェアとエンジンの真定数 + 設定の入口
;
; 各 .s は .include "constants.inc" のみ。
; 調整してよい数値は末尾で読む config.inc に集約する。
; ============================================================

; ---- PPUレジスタ ----
PPUCTRL   = $2000
PPUMASK   = $2001
PPUSTATUS = $2002
OAMADDR   = $2003
OAMDATA   = $2004
PPUSCROLL = $2005
PPUADDR   = $2006
PPUDATA   = $2007
OAMDMA    = $4014

PPUCTRL_NMI_ON  = %10010000
PPUCTRL_NMI_OFF = %00010000

; ---- コントローラ ----
JOYPAD1   = $4016
JOYPAD2   = $4017

BTN_A      = %10000000
BTN_B      = %01000000
BTN_SELECT = %00100000
BTN_START  = %00010000
BTN_UP     = %00001000
BTN_DOWN   = %00000100
BTN_LEFT   = %00000010
BTN_RIGHT  = %00000001

; ---- 状態 ----
STATE_TITLE    = 0
STATE_GAME     = 1
STATE_PAUSE    = 2
STATE_GAMEOVER = 3
STATE_CONFIG   = 4

; ---- NMI/CPU フレーム同期フラグ (sync_flags の bit 定義) ----
SYNC_NMIREADY = %00000001   ; bit0: NMI入場許可
SYNC_CPUREADY = %00000010   ; bit1: CPU入場許可
SYNC_CPUDONE  = %00000100   ; bit2: CPU処理完了
SYNC_FLAGS_INIT     = (SYNC_NMIREADY | SYNC_CPUDONE)
SYNC_FLAGS_NMI_DONE = (SYNC_NMIREADY | SYNC_CPUREADY)

; ---- APUレジスタ ----
SND1_CTRL  = $4000
SND1_LO    = $4002
SND1_HI    = $4003
SND2_CTRL  = $4004
SND2_LO    = $4006
SND2_HI    = $4007
NOISE_CTRL = $400C
NOISE_FREQ = $400E
NOISE_LEN  = $400F
SND_STATUS = $4015

SND_DUTY_12_5 = %00000000
SND_DUTY_25   = %01000000
SND_DUTY_50   = %10000000
SND_DUTY_25N  = %11000000

SND_FLAG_HALT = %00100000
SND_FLAG_CVOL = %00010000

SND1_DUTY = SND_DUTY_50     ; Pulse1 / BGM 1ch
SND2_DUTY = SND_DUTY_25     ; Pulse2 / BGM 2ch・SFX

SND1_CTRL_BASE = SND1_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
SND2_CTRL_BASE = SND2_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
SND1_CTRL_MUTE = SND1_CTRL_BASE
SND2_CTRL_MUTE = SND2_CTRL_BASE

; $4015: Pulse1・Pulse2・Noise を有効化する。
SND_ENABLE_MASK = %00001011

; ---- 譜面データ規約 (BGM/SFX共通、doc/SCORE_SPEC.txt) ----
SND_TERM        = 0
SND_CONNECT_ON  = 2
SND_CONNECT_OFF = 3
SND_LOOP        = 13
SND_REST        = 32
SND_NOTE_MIN    = 33
SND_NOTE_MAX    = 126

; ---- 画面・ネームテーブル ----
BG_NT_ADDR   = $2000        ; 固定HUD / タイトル / ゲームオーバー用
PLAY_NT_ADDR = $2400        ; 縦スクロールプレイフィールド用
TILE_BLANK   = ' '

; ---- 敵種別 ----
EN_SCOUT    = 0   ; 'v' サイン波・直進編隊
EN_DART     = 1   ; 'Y' 斜め高速突撃
EN_SPINNER  = 2   ; 'X'/'+' 回転・狙い撃ち
EN_CRUISER  = 3   ; 'W' 大型・3方向弾
EN_ASTEROID = 4   ; 'O' 小惑星・高耐久

; ---- アイテム種別 ----
IT_POWER = 0      ; 'P' 武器レベルUP
IT_BOMB  = 1      ; 'B' ボム+1
IT_LIFE  = 2      ; 'H' 1UP

; ---- ノイズSFX種別 ----
NOISE_NONE       = 0
NOISE_HIT        = 1
NOISE_EXPLODE_SM = 2
NOISE_EXPLODE_LG = 3
NOISE_BOMB       = 4

; ---- ゲーム内サブフェーズ ----
PHASE_PLAY    = 0
PHASE_WARNING = 1
PHASE_BOSS    = 2
PHASE_CLEAR   = 3

; ---- 調整用の設定 ----
.include "config.inc"
