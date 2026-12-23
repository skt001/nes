; ============================================================
; rng.s - 8bit乱数生成(RNG.md参照。ただし呼び出し側の利用規約
; (NEStHack固有のマスク規則等)には従わず、生成アルゴリズムと
; テーブルのみを流用する)。
;
; index256/index255をそれぞれ独立に進める2テーブル(RND_256/RND_255)
; をXORして1byteを返す。周期はLCM(256,255)=65280。
; ============================================================

.include "ram.inc"

.import rng_table_256, rng_table_255

.export rng_init
.export rng_next

.segment "CODE"

; ------------------------------------------------------------
; rng_init - rng状態を初期化する(RNG.mdのinitialize_rng)
;   in: A = シード値(呼び出し側はframe_counterを渡す想定)
;   破壊: A, X, Y
; ------------------------------------------------------------
.proc rng_init
    sta rng_init_seed       ; シード値を退避(index256計算まで必要)
    sta rng_index255
    tax                     ; X = 残り回数
    beq @setIndex256
@loop:
    jsr rng_next            ; rng_nextはXを変更しないため、ループ回数を維持できる
    dex
    bne @loop
@setIndex256:
    lda rng_init_seed
    eor #$A5
    sta rng_index256
    rts
.endproc

; ------------------------------------------------------------
; rng_next - 次の乱数を1byte返す(A)。呼び出し元のXレジスタは変更
; しないが、Yレジスタはrng_index256/255の読み書きに内部で使うため
; 呼び出し前の値を復元しない(呼び出し側でYの値を跨いで使いたい
; 場合は、呼び出し前後で自前の退避・復元が必要)。
; 破壊: A, Y
; ------------------------------------------------------------
.proc rng_next
    ldy rng_index256
    lda rng_table_256,y
    sta rng_value256        ; value256を退避
    iny
    sty rng_index256

    ldy rng_index255
    cpy #255                 ; rng_table_255の有効な添字は0-254。
    bne @idx255InRange        ; rng_index255が255(範囲外)のまま読むと
    ldy #0                    ; テーブル外を読むため、読む前に0へ補正する
@idx255InRange:               ; (rng_init/rng_nextのどちらでも255が
                               ; そのまま残る経路をふさぐ)
    lda rng_table_255,y
    iny
    cpy #255
    bne @storeIdx255
    ldy #0
@storeIdx255:
    sty rng_index255

    eor rng_value256         ; value255 xor value256
    rts
.endproc

