; ============================================================
; constants.inc - ハードウェアとエンジンの真定数 + 設定の入口
;
; 各 .s は .include "constants.inc" のみ。調整してよい数値は
; 末尾で読む config.inc に集約する。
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

; NMI生成の有無(bit7)のみが描画ON/OFFの切り替え対象。
; 背景とスプライトは同じフォントを別パターンテーブルに持つため、
; パターンテーブル選択ビットの値によらず、同じ見た目になる。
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
STATE_TITLE     = 0
STATE_GAME      = 1
STATE_PAUSE     = 2

; ---- NMI/CPU フレーム同期フラグ (sync_flags の bit 定義) ----
; 1バイトにパックし、NMI末尾の更新は1命令のストアでアトミックに行う。
SYNC_NMIREADY = %00000001   ; bit0: NMI入場許可
SYNC_CPUREADY = %00000010   ; bit1: CPU入場許可
SYNC_CPUDONE  = %00000100   ; bit2: CPU処理完了
; 初期値 (nmiready=1, cpuready=0, cpudone=1)
SYNC_FLAGS_INIT = (SYNC_NMIREADY | SYNC_CPUDONE)
; NMI末尾で一括セットする値 (nmiready=1, cpuready=1, cpudone=0)
SYNC_FLAGS_NMI_DONE = (SYNC_NMIREADY | SYNC_CPUREADY)

; ---- APUレジスタ ----
; SND1_*=Pulse1(BGM 1chとDTMF低群が共有)、SND2_*=Pulse2(BGM 2ch・SFX・DTMF高群・モールスが共有)
SND1_CTRL = $4000
SND1_LO   = $4002
SND1_HI   = $4003
SND2_CTRL = $4004
SND2_LO   = $4006
SND2_HI   = $4007
SND_STATUS = $4015
NOISE_CTRL = $400C
NOISE_FREQ = $400E
NOISE_LEN  = $400F

; Pulse $4000/$4004 制御byte。
; bit7-6=duty / bit5=length halt / bit4=constant volume / bit3-0=音量(configでOR)
; duty: 00=12.5%  01=25%  10=50%  11=25%(反転)
SND_DUTY_12_5 = %00000000
SND_DUTY_25   = %01000000
SND_DUTY_50   = %10000000
SND_DUTY_25N  = %11000000

SND_FLAG_HALT = %00100000
SND_FLAG_CVOL = %00010000

; ch ごとの duty（波形差し替えはここ）
SND1_DUTY = SND_DUTY_50     ; Pulse1 / BGM 1ch
SND2_DUTY = SND_DUTY_25     ; Pulse2 / BGM 2ch・SFX

SND1_CTRL_BASE = SND1_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
SND2_CTRL_BASE = SND2_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
SND1_CTRL_MUTE = SND1_CTRL_BASE
SND2_CTRL_MUTE = SND2_CTRL_BASE

; ---- DTMF (dtmf.s、doc/DTMF_SPEC.txt) ----
; 2つのPulseを同じ波形で鳴らす。50%は、0/1の並びが半周期で反転するため
; 偶数次の高調波が出ない。
DTMF_DUTY      = SND_DUTY_50
DTMF_CTRL_BASE = DTMF_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
DTMF_CTRL_MUTE = DTMF_CTRL_BASE
DTMF_TERM = 0         ; 譜面の終端(エンジンは停止する)
DTMF_REST = ','       ; 休止記号(無音で DTMF_REST_FRAMES フレーム待つ)

; ---- モールス (morse.s、doc/MORSE_SPEC.txt) ----
; Pulse2を50%dutyで鳴らす。DTMFと同じく、偶数次の高調波が出ない波形。
MORSE_DUTY      = SND_DUTY_50
MORSE_CTRL_BASE = MORSE_DUTY | SND_FLAG_HALT | SND_FLAG_CVOL
MORSE_CTRL_MUTE = MORSE_CTRL_BASE
MORSE_TERM = 0        ; 譜面の終端(エンジンは停止する)
MORSE_SPACE = ' '     ; 単語の区切り(無音で単位長4つ分待つ)

; $4015: Pulse1・Pulse2・Noise を有効化する。
SND_ENABLE_MASK = %00001011

; ノイズ効果音の種別 (noise_sfx.s)。番号はそのまま優先度 (大きいほど強い)。
; 種別番号はエンジンの表の添字と優先度を兼ねる真定数のため、調整値の
; config.inc ではなくここに置く(音量・持続は noise_sfx.s の表で調整)。
NOISE_NONE       = 0
NOISE_HIT        = 1
NOISE_EXPLODE_SM = 2
NOISE_EXPLODE_LG = 3
NOISE_BOMB       = 4

; ---- 譜面データ規約 (BGM/SFX共通、doc/SCORE_SPEC.txt) ----
; 1byteが1つの記号。
;   0x21-0x7E(SND_NOTE_MIN-SND_NOTE_MAX) : 音。値がノート番号(period_lo/hiの添字)
;   0x20(SND_REST) : 休符
;   0x00,0x02,0x03,0x0D : 制御記号
;   上記以外の制御域 : 予約。時間を消費せず無視
; 音と休符は1単位長(note_ticksフレーム)を消費し、制御記号は消費しない。
SND_TERM = 0          ; 終端(エンジンは停止する)
SND_CONNECT_ON = 2    ; $02(STX)。接続状態を有効にする
SND_CONNECT_OFF = 3   ; $03(ETX)。接続状態を無効にする
SND_LOOP = 13         ; $0D(CR)。譜面の先頭へ戻る
SND_REST = 32         ; $20(スペース)。休符
SND_NOTE_MIN = 33     ; $21。音の最小値
SND_NOTE_MAX = 126    ; $7E。音の最大値

; ---- 画面 ----
BG_NT_ADDR = $2000
BG_ATTR_ADDR = BG_NT_ADDR + $03C0   ; 属性テーブル先頭(タイル960byteの後)
TILE_BLANK = ' '      ; ネームテーブル埋め・空白(ASCIIコード$20)

; ============================================================
; 調整用の設定（性質別）。調整は config.inc を開く。
; ============================================================
.include "config.inc"
