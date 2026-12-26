; ============================================================
; header.s - iNES 1.0 ヘッダ
; Mapper 0 (NROM-256) / PRG 32KiB / CHR 8KiB
;
; ミラーリングは垂直。
; ROMサイズはヘッダの宣言値とリンカ設定(nrom256.cfg)の両方で
; 固定する。どちらか一方だけを変えてもサイズは変わらず、
; ズレたままでは検証(debug/verify_rom.py)で不一致になる。
; ============================================================

.segment "HEADER"
    .byte "NES", $1A   ; iNES シグネチャ
    .byte 2             ; PRG-ROM 16KiB単位 x2 = 32KiB
    .byte 1             ; CHR-ROM 8KiB単位 x1 = 8KiB
    .byte $01            ; flags6: mapper下位4bit=0, 垂直ミラーリング(bit0=1)
    .byte $00            ; flags7: mapper上位4bit=0
    .byte $00, $00, $00, $00, $00, $00, $00, $00  ; flags8-15 (未使用)
