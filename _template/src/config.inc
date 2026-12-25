; ============================================================
; config.inc - 調整用の設定数値
;
; constants.inc の末尾からのみ include される（単体では読まない）。
; SAMPLE_ 接頭辞の定数はサンプル状態(state_game.s)のものである。
; サンプルを差し替えるときは、この節ごと置き換える。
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
; サンプル状態(state_game.s)の設定
; ============================================================
; 画面は横256ドット×縦240ドット、スプライトは8x8ドットである。
; sample_x はOAMのX(左端)、sample_y はOAMのYである。
; OAMのYは表示位置より1走査遅れるため、表示位置はY+1になる。
; そのためスプライト全体が画面内に収まる範囲は次のとおりである。
; 左端Xは0から248(256-8)、上端の表示位置は1から232となり、
; OAMのYは0から231(240-8-1)である。
; 表示位置0には置けないため、上端は走査1が最上端である。
SAMPLE_START_X = 120
SAMPLE_START_Y = 100
SAMPLE_MIN_X   = 0
SAMPLE_MAX_X   = 248
SAMPLE_MIN_Y   = 0
SAMPLE_MAX_Y   = 231
SAMPLE_TILE    = '@'   ; 動くスプライトのタイル(ASCIIコード$40)

; ============================================================
; サウンド (音量とテンポ既定) — レジスタ/譜面記号は constants.inc
; ============================================================
BGM_VOL = 15
SFX_VOL = 15
; duty/halt/cvol は constants の SND1/2_CTRL_BASE。音量だけここで載せる。
SND_CTRL_BGM1 = SND1_CTRL_BASE | BGM_VOL   ; Pulse1
SND_CTRL_BGM2 = SND2_CTRL_BASE | BGM_VOL   ; Pulse2 BGM
SND_CTRL_SFX  = SND2_CTRL_BASE | SFX_VOL   ; Pulse2 SFX

; エンジン init 時の note_ticks 既定(譜面未再生時)。曲別は bgm_data.s / sfx_data.s。
BGM_NOTE_TICKS = 30
SFX_NOTE_TICKS = 6

; ============================================================
; DTMF (dtmf.s)
; ============================================================
; 低群をPulse1、高群をPulse2が鳴らす。duty/halt/cvol は constants の DTMF_CTRL_BASE。
DTMF_VOL_LOW  = 15
DTMF_VOL_HIGH = 15
DTMF_CTRL_LOW  = DTMF_CTRL_BASE | DTMF_VOL_LOW    ; Pulse1
DTMF_CTRL_HIGH = DTMF_CTRL_BASE | DTMF_VOL_HIGH   ; Pulse2

; 長さ(フレーム数。いずれも1以上)。電話の規格では、音も間隔も40ms以上。
DTMF_TONE_FRAMES = 5     ; 1キーの音(NTSCで約83ms)
DTMF_GAP_FRAMES  = 5     ; 音の後の無音(キーの間隔)
DTMF_REST_FRAMES = 30    ; 休止記号1つ分の無音

; ============================================================
; モールス (morse.s)
; ============================================================
; Pulse2を固定周波数で鳴らす。duty/halt/cvol は constants の MORSE_CTRL_BASE。
MORSE_VOL  = 15
MORSE_CTRL = MORSE_CTRL_BASE | MORSE_VOL    ; Pulse2

; 音の高さ。目標700Hzに対して、タイマ値は
; round(1789773 / (16 * 700)) - 1 = 159 で、実際の周波数は
; 1789773 / (16 * (159 + 1)) = 約699Hz になる。
MORSE_TIMER_LO = 159

; 単位長(短点1つ分のフレーム数。1以上63以下)。短点1、長点3、符号間1、
; 文字間3、単語間7の標準比で鳴らす。6フレームはNTSCで約0.1秒で、
; 標準語(PARIS=単位長50個分)換算で約12WPMになる。
MORSE_UNIT_FRAMES = 6

; ============================================================
; VRAM転送キュー(vram_queue.s)の設定
; ============================================================
VRAM_QUEUE_MAX = 16         ; キューに積めるタイル書き込みの上限
