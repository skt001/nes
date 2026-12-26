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
STATE_HELP      = 3
STATE_END       = 4
STATE_MAP       = 5     ; 3D表示(dungeon)のマップ画面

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
; SND1_*=Pulse1(BGM 1ch)、SND2_*=Pulse2(BGM 2chとSFXが共有)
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

; $4015: Pulse1・Pulse2のみ有効化する。
SND_ENABLE_MASK = %00001011

; ノイズ効果音の種別 (noise_sfx.s)。番号はそのまま優先度。
NOISE_NONE = 0
NOISE_HIT = 1
NOISE_EXPLODE_SM = 2
NOISE_EXPLODE_LG = 3
NOISE_BOMB = 4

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
BG_ATTR_ADDR = BG_NT_ADDR + $03C0
TILE_BLANK = ' '      ; ネームテーブル埋め・空白(ASCIIコード$20)

; ============================================================
; 調整用の設定（性質別）。調整は config.inc を開く。
; ============================================================
.include "config.inc"

; ---- GLYPH DEPTHS ----
MAP_W = 28
MAP_H = 20
MAP_X0 = 2
MAP_Y0 = 2
MAX_ENEMIES = 7
REPOP_INTERVAL = 24   ; リポップ判定の間隔(ターン)
MAX_ITEMS = 12
; アイテムとFOEの共通枠。前MAX_ENEMIES枠がFOE、後MAX_ITEMS枠がアイテム。
; ent_x: アイテム種別3bit + x5bit、ent_y: FOE種別3bit + y5bit。
; アイテムはent_y上位が7、FOEはent_x上位が7、両方7なら空き枠。
; hpはFOE分だけ別配列。タイマーは持たずframe_counterのマスクで代用する。
MAX_ENTITIES = MAX_ENEMIES + MAX_ITEMS
ENT_ITEM0 = MAX_ENEMIES
ENT_EMPTY = 7
ENT_TYPE_MASK = $E0
ENT_COORD_MASK = $1F

; 共通枠の読み出し。X=添字、Aへ値。破壊: A
.macro ENT_LOAD_X
    lda ent_x,x
    and #ENT_COORD_MASK
.endmacro
.macro ENT_LOAD_Y
    lda ent_y,x
    and #ENT_COORD_MASK
.endmacro
.macro ENT_LOAD_ITEM_TYPE
    lda ent_x,x
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
.endmacro
.macro ENT_LOAD_FOE_TYPE
    lda ent_y,x
    lsr a
    lsr a
    lsr a
    lsr a
    lsr a
.endmacro
; 空き枠ならZ=1 (両方の上位3bitが7)。破壊: A
.macro ENT_TEST_EMPTY
    lda ent_x,x
    and ent_y,x
    and #ENT_TYPE_MASK
    cmp #ENT_TYPE_MASK
.endmacro
MAX_ROOMS = 6
TILE_WALL = 0
TILE_FLOOR = 1
TILE_CORRIDOR = 2
TILE_STAIRS = 3
ITEM_POTION = 0
ITEM_SCROLL = 1
ITEM_SWORD = 2
ITEM_ARMOR = 3
ITEM_GOLD = 4
ITEM_GEM = 5
ITEM_AMULET = 6
EN_RAT = 0
EN_GOBLIN = 1
EN_SKELETON = 2
EN_ORC = 3
EN_TROLL = 4
EN_DRAGON = 5
SMART_RANGE = 8
ASTAR_OPEN_MAX = 48
TILE_MASK = $03
ASTAR_VISITED = $04
ASTAR_CLOSED = $08
