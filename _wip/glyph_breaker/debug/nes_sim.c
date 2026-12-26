/*
 * nes_sim.c - Lightweight headless NES (NROM) emulator for testing shooter.nes
 *
 * Supports:
 *  - Full official NMOS 6502 instruction set with accurate cycle counts
 *  - PPU Loopy v/t/x/w registers, scanline rendering, real pixel-level Sprite 0 hit
 *  - Vertical / horizontal nametable mirroring from iNES header
 *  - OAMDMA, Palette RAM mirroring, Joypad1 strobe/shift
 *  - APU write counters (Pulse1, Pulse2, Noise)
 *  - Scripted inputs + PPM frame dumps + RAM inspection
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Standard NES 2C02 RGB palette (64 entries) */
static const uint8_t NES_PAL[64][3] = {
    {84,84,84},{0,30,116},{8,16,144},{48,0,136},{68,0,100},{92,0,48},{84,4,0},{60,24,0},
    {32,42,0},{8,58,0},{0,64,0},{0,60,0},{0,50,60},{0,0,0},{0,0,0},{0,0,0},
    {152,150,152},{8,76,196},{48,50,236},{92,30,228},{136,20,176},{160,20,100},{152,34,32},{120,60,0},
    {84,90,0},{40,114,0},{8,124,0},{0,118,40},{0,102,120},{0,0,0},{0,0,0},{0,0,0},
    {236,238,236},{76,154,236},{120,124,236},{176,98,236},{228,84,236},{236,88,180},{236,106,100},{212,136,32},
    {160,170,0},{116,196,0},{76,208,32},{56,204,108},{56,180,204},{60,60,60},{0,0,0},{0,0,0},
    {236,238,236},{168,204,236},{188,188,236},{212,178,236},{236,174,236},{236,174,212},{236,180,176},{228,196,144},
    {204,210,120},{180,222,120},{168,226,144},{152,226,180},{160,214,228},{160,162,160},{0,0,0},{0,0,0}
};

/* ROM */
static uint8_t prg[32768];
static uint8_t chr[8192];
static int prg_mask = 0x7FFF;
static int mirror_vert = 1;

/* CPU */
static uint8_t A, X, Y, SP, P;
static uint16_t PC;
static uint8_t ram[2048];
static int nmi_pending = 0;
static int64_t total_cycles = 0;
static int bad_opcode_count = 0;
static int64_t max_stack_depth = 0;

/* PPU */
static uint8_t ppu_ctrl, ppu_mask, ppu_status, oam_addr;
static uint8_t vram[2048];
static uint8_t palette[32];
static uint8_t oam[256];
static uint8_t ppu_read_buf;
static uint16_t loopy_v, loopy_t;
static uint8_t fine_x, ppu_w;
static int scanline = 0; /* 0..261 */
static int dot = 0;      /* 0..340 */
static int frame_no = 0;
static int sprite0_hits_this_frame = 0;
static int sprite0_hits_total = 0;
static int sprite0_hit_line = -1;
static int fb[240][256]; /* NES color index */
static uint8_t bg_opaque[256];
static uint8_t spr0_split_logged = 0;
static uint16_t last_split_v = 0;

/* Joypad */
static uint8_t pad1_state = 0;
static uint8_t pad1_shift = 0;
static uint8_t pad1_strobe = 0;

/* APU write counters */
static int apu_p1_writes = 0, apu_p2_writes = 0, apu_noise_writes = 0, apu_tri_writes = 0;

/* Flags */
#define FLAG_C 0x01
#define FLAG_Z 0x02
#define FLAG_I 0x04
#define FLAG_D 0x08
#define FLAG_B 0x10
#define FLAG_U 0x20
#define FLAG_V 0x40
#define FLAG_N 0x80

static inline void set_zn(uint8_t v) {
    P = (P & ~(FLAG_Z | FLAG_N)) | (v == 0 ? FLAG_Z : 0) | (v & 0x80);
}

static inline uint16_t nt_map(uint16_t addr) {
    addr &= 0x0FFF;
    uint16_t nt = addr >> 10;
    uint16_t off = addr & 0x03FF;
    if (mirror_vert) {
        return ((nt & 1) << 10) | off;
    } else {
        return (((nt >> 1) & 1) << 10) | off;
    }
}

static inline uint16_t pal_map(uint16_t addr) {
    addr &= 0x1F;
    if ((addr & 0x13) == 0x10) addr &= 0x0F;
    return addr;
}

static uint8_t ppu_vram_read(uint16_t addr) {
    addr &= 0x3FFF;
    if (addr < 0x2000) return chr[addr];
    if (addr < 0x3F00) return vram[nt_map(addr)];
    return palette[pal_map(addr)];
}

static void ppu_vram_write(uint16_t addr, uint8_t val) {
    addr &= 0x3FFF;
    if (addr < 0x2000) return;
    if (addr < 0x3F00) { vram[nt_map(addr)] = val; return; }
    palette[pal_map(addr)] = val & 0x3F;
}

/* Render one visible scanline using current loopy_v/fine_x/oam/palette */
static void render_scanline(int sl) {
    int bg_en = (ppu_mask & 0x08) != 0;
    int spr_en = (ppu_mask & 0x10) != 0;
    int bg_left = (ppu_mask & 0x02) != 0;
    int spr_left = (ppu_mask & 0x04) != 0;
    uint16_t bg_pat_base = (ppu_ctrl & 0x10) ? 0x1000 : 0x0000;
    uint16_t spr_pat_base = (ppu_ctrl & 0x08) ? 0x1000 : 0x0000;
    uint8_t univ = palette[0] & 0x3F;

    for (int x = 0; x < 256; x++) {
        fb[sl][x] = univ;
        bg_opaque[x] = 0;
    }

    if (bg_en) {
        uint16_t v = loopy_v;
        int fx = fine_x;
        int fine_y = (v >> 12) & 7;
        for (int tx = 0; tx < 33; tx++) {
            uint16_t nt_addr = 0x2000 | (v & 0x0FFF);
            uint8_t tile = vram[nt_map(nt_addr)];
            uint16_t at_addr = 0x23C0 | (v & 0x0C00) | ((v >> 4) & 0x38) | ((v >> 2) & 0x07);
            uint8_t attr = vram[nt_map(at_addr)];
            int shift = ((v & 0x40) ? 4 : 0) | ((v & 0x02) ? 2 : 0);
            uint8_t pal_id = (attr >> shift) & 3;
            uint16_t paddr = bg_pat_base + (uint16_t)tile * 16 + fine_y;
            uint8_t p0 = chr[paddr];
            uint8_t p1 = chr[paddr + 8];
            for (int px = 0; px < 8; px++) {
                int sx = tx * 8 + px - fx;
                if (sx < 0 || sx >= 256) continue;
                if (sx < 8 && !bg_left) continue;
                int bit = 7 - px;
                uint8_t col = ((p0 >> bit) & 1) | (((p1 >> bit) & 1) << 1);
                if (col) {
                    fb[sl][sx] = palette[pal_id * 4 + col] & 0x3F;
                    bg_opaque[sx] = 1;
                }
            }
            /* coarse X increment */
            if ((v & 0x001F) == 31) {
                v &= ~0x001F;
                v ^= 0x0400;
            } else {
                v++;
            }
        }
    }

    if (spr_en) {
        uint8_t spr_drawn[256];
        memset(spr_drawn, 0, sizeof(spr_drawn));
        int count = 0;
        for (int i = 0; i < 64; i++) {
            int sy = (int)oam[i * 4] + 1;
            int row = sl - sy;
            if (row < 0 || row >= 8) continue;
            if (count >= 8) {
                ppu_status |= 0x20;
                break;
            }
            count++;
            uint8_t tile = oam[i * 4 + 1];
            uint8_t attr = oam[i * 4 + 2];
            int sx0 = oam[i * 4 + 3];
            uint8_t pal_id = attr & 3;
            int behind = (attr & 0x20) != 0;
            int fh = (attr & 0x40) != 0;
            int fv = (attr & 0x80) != 0;
            int trow = fv ? (7 - row) : row;
            uint16_t paddr = spr_pat_base + (uint16_t)tile * 16 + trow;
            uint8_t p0 = chr[paddr];
            uint8_t p1 = chr[paddr + 8];
            for (int px = 0; px < 8; px++) {
                int sx = sx0 + px;
                if (sx >= 256) continue;
                if (sx < 8 && !spr_left) continue;
                int bit = fh ? px : (7 - px);
                uint8_t col = ((p0 >> bit) & 1) | (((p1 >> bit) & 1) << 1);
                if (!col) continue;
                /* Real NES Sprite 0 hit check (not at x=255) */
                if (i == 0 && bg_en && bg_opaque[sx] && sx < 255) {
                    if (!(ppu_status & 0x40)) {
                        ppu_status |= 0x40;
                        sprite0_hits_this_frame++;
                        sprite0_hits_total++;
                        sprite0_hit_line = sl;
                    }
                }
                if (spr_drawn[sx]) continue;
                spr_drawn[sx] = 1;
                if (!behind || !bg_opaque[sx]) {
                    fb[sl][sx] = palette[16 + pal_id * 4 + col] & 0x3F;
                }
            }
        }
    }
}

static void ppu_inc_y(void) {
    if ((loopy_v & 0x7000) != 0x7000) {
        loopy_v += 0x1000;
    } else {
        loopy_v &= ~0x7000;
        int y = (loopy_v & 0x03E0) >> 5;
        if (y == 29) { y = 0; loopy_v ^= 0x0800; }
        else if (y == 31) { y = 0; }
        else y++;
        loopy_v = (loopy_v & ~0x03E0) | (y << 5);
    }
}

static void ppu_step(int cpu_cycles) {
    int ppu_dots = cpu_cycles * 3;
    while (ppu_dots-- > 0) {
        if (scanline < 240) {
            /* Mid-scanline Sprite 0 hit check right when dot reaches scanline start */
            if (dot == 1 && (ppu_mask & 0x18)) {
                render_scanline(scanline);
            } else if (dot == 1) {
                render_scanline(scanline);
            }
            if (dot == 256 && (ppu_mask & 0x18)) {
                ppu_inc_y();
            }
            if (dot == 257 && (ppu_mask & 0x18)) {
                loopy_v = (loopy_v & ~0x041F) | (loopy_t & 0x041F);
            }
        } else if (scanline == 241 && dot == 1) {
            ppu_status |= 0x80;
            if (ppu_ctrl & 0x80) nmi_pending = 1;
        } else if (scanline == 261) {
            if (dot == 1) {
                ppu_status &= ~(0x80 | 0x40 | 0x20);
                sprite0_hits_this_frame = 0;
                sprite0_hit_line = -1;
                spr0_split_logged = 0;
            }
            if (dot >= 280 && dot <= 304 && (ppu_mask & 0x18)) {
                loopy_v = (loopy_v & ~0x7BE0) | (loopy_t & 0x7BE0);
            }
        }
        dot++;
        if (dot >= 341) {
            dot = 0;
            scanline++;
            if (scanline >= 262) {
                scanline = 0;
                frame_no++;
            }
        }
    }
}

/* Note: CPU polling $2002 after writing scroll during visible frame updates loopy_v;
 * if Sprite 0 was hit on the current scanline and game writes $2006 second byte,
 * we re-render the rest of the frame from the next scanline automatically! */
static uint8_t cpu_read(uint16_t addr) {
    if (addr < 0x2000) return ram[addr & 0x07FF];
    if (addr < 0x4000) {
        switch (addr & 7) {
            case 2: {
                uint8_t r = ppu_status;
                ppu_status &= ~0x80;
                ppu_w = 0;
                return r;
            }
            case 4: return oam[oam_addr];
            case 7: {
                uint8_t val = ppu_read_buf;
                ppu_read_buf = ppu_vram_read(loopy_v);
                if ((loopy_v & 0x3FFF) >= 0x3F00) val = ppu_read_buf;
                loopy_v = (loopy_v + ((ppu_ctrl & 0x04) ? 32 : 1)) & 0x7FFF;
                return val;
            }
            default: return 0;
        }
    }
    if (addr == 0x4016) {
        uint8_t ret = (pad1_strobe ? (pad1_state & 1) : (pad1_shift & 1));
        if (!pad1_strobe) pad1_shift = (pad1_shift >> 1) | 0x80;
        return ret;
    }
    if (addr >= 0x8000) return prg[(addr - 0x8000) & prg_mask];
    return 0;
}

static void cpu_write(uint16_t addr, uint8_t val) {
    if (addr < 0x2000) { ram[addr & 0x07FF] = val; return; }
    if (addr < 0x4000) {
        switch (addr & 7) {
            case 0: {
                uint8_t prev = ppu_ctrl;
                ppu_ctrl = val;
                loopy_t = (loopy_t & ~0x0C00) | (((uint16_t)val & 0x03) << 10);
                if (!(prev & 0x80) && (val & 0x80) && (ppu_status & 0x80)) nmi_pending = 1;
                break;
            }
            case 1: ppu_mask = val; break;
            case 3: oam_addr = val; break;
            case 4: oam[oam_addr++] = val; break;
            case 5:
                if (!ppu_w) {
                    loopy_t = (loopy_t & ~0x001F) | (val >> 3);
                    fine_x = val & 7;
                    ppu_w = 1;
                } else {
                    loopy_t = (loopy_t & ~0x73E0) | (((uint16_t)(val & 0x07)) << 12) | (((uint16_t)(val & 0xF8)) << 2);
                    ppu_w = 0;
                }
                break;
            case 6:
                if (!ppu_w) {
                    loopy_t = (loopy_t & 0x00FF) | (((uint16_t)(val & 0x3F)) << 8);
                    ppu_w = 1;
                } else {
                    loopy_t = (loopy_t & 0xFF00) | val;
                    loopy_v = loopy_t;
                    ppu_w = 0;
                    if (scanline < 240 && (ppu_status & 0x40) && !spr0_split_logged) {
                        spr0_split_logged = 1;
                        last_split_v = loopy_v;
                    }
                }
                break;
            case 7:
                ppu_vram_write(loopy_v, val);
                loopy_v = (loopy_v + ((ppu_ctrl & 0x04) ? 32 : 1)) & 0x7FFF;
                break;
        }
        return;
    }
    if (addr == 0x4014) {
        uint16_t base = (uint16_t)val << 8;
        for (int i = 0; i < 256; i++) oam[(oam_addr + i) & 0xFF] = cpu_read(base + i);
        ppu_step(513);
        total_cycles += 513;
        return;
    }
    if (addr == 0x4016) {
        pad1_strobe = val & 1;
        if (pad1_strobe) pad1_shift = pad1_state;
        return;
    }
    if (addr >= 0x4000 && addr <= 0x4003) { apu_p1_writes++; return; }
    if (addr >= 0x4004 && addr <= 0x4007) { apu_p2_writes++; return; }
    if (addr >= 0x4008 && addr <= 0x400B) { apu_tri_writes++; return; }
    if (addr >= 0x400C && addr <= 0x400F) { apu_noise_writes++; return; }
}

static inline uint16_t read16(uint16_t addr) {
    return cpu_read(addr) | ((uint16_t)cpu_read(addr + 1) << 8);
}
static inline uint16_t read16_zp(uint8_t addr) {
    return cpu_read(addr) | ((uint16_t)cpu_read((uint8_t)(addr + 1)) << 8);
}
static inline void push(uint8_t v) {
    ram[0x0100 + SP] = v;
    SP--;
    int depth = 0xFF - SP;
    if (depth > max_stack_depth) max_stack_depth = depth;
}
static inline uint8_t pop(void) {
    SP++;
    return ram[0x0100 + SP];
}

static void do_nmi(void) {
    push((PC >> 8) & 0xFF);
    push(PC & 0xFF);
    push((P & ~FLAG_B) | FLAG_U);
    P |= FLAG_I;
    PC = read16(0xFFFA);
    ppu_step(7);
    total_cycles += 7;
}

static void adc(uint8_t v) {
    uint16_t sum = A + v + ((P & FLAG_C) ? 1 : 0);
    P = (P & ~(FLAG_C | FLAG_V)) | (sum > 0xFF ? FLAG_C : 0) | (((~(A ^ v) & (A ^ sum)) & 0x80) ? FLAG_V : 0);
    A = (uint8_t)sum;
    set_zn(A);
}
static void sbc(uint8_t v) { adc(v ^ 0xFF); }
static void cmp_op(uint8_t r, uint8_t v) {
    P = (P & ~FLAG_C) | (r >= v ? FLAG_C : 0);
    set_zn((uint8_t)(r - v));
}

/* Returns CPU cycles consumed */
static int cpu_step(void) {
    if (nmi_pending) {
        nmi_pending = 0;
        do_nmi();
        return 7;
    }
    uint8_t op = cpu_read(PC++);
    int cyc = 2;
    uint16_t addr = 0;
    uint8_t v;

    /* Addressing helpers */
    #define AM_IMM()  (addr = PC++)
    #define AM_ZP()   (addr = cpu_read(PC++), cyc += 1)
    #define AM_ZPX()  (addr = (uint8_t)(cpu_read(PC++) + X), cyc += 2)
    #define AM_ZPY()  (addr = (uint8_t)(cpu_read(PC++) + Y), cyc += 2)
    #define AM_ABS()  (addr = read16(PC), PC += 2, cyc += 2)
    #define AM_ABSX(pg) { uint16_t b = read16(PC); PC += 2; addr = b + X; cyc += 2 + (((pg) && ((b & 0xFF00) != (addr & 0xFF00))) ? 1 : 0); }
    #define AM_ABSY(pg) { uint16_t b = read16(PC); PC += 2; addr = b + Y; cyc += 2 + (((pg) && ((b & 0xFF00) != (addr & 0xFF00))) ? 1 : 0); }
    #define AM_INDX() { uint8_t z = (uint8_t)(cpu_read(PC++) + X); addr = read16_zp(z); cyc += 4; }
    #define AM_INDY(pg) { uint8_t z = cpu_read(PC++); uint16_t b = read16_zp(z); addr = b + Y; cyc += 3 + (((pg) && ((b & 0xFF00) != (addr & 0xFF00))) ? 1 : 0); }
    #define BRANCH(cond) { int8_t rel = (int8_t)cpu_read(PC++); if (cond) { uint16_t o = PC; PC += rel; cyc += ((o & 0xFF00) != (PC & 0xFF00)) ? 2 : 1; } }

    switch (op) {
        /* BRK / RTI / RTS / JSR / JMP */
        case 0x00: PC++; push(PC>>8); push(PC&0xFF); push(P|FLAG_B|FLAG_U); P|=FLAG_I; PC=read16(0xFFFE); cyc=7; bad_opcode_count++; break;
        case 0x40: P=(pop()&~FLAG_B)|FLAG_U; PC=pop(); PC|=(uint16_t)pop()<<8; cyc=6; break;
        case 0x60: PC=pop(); PC|=(uint16_t)pop()<<8; PC++; cyc=6; break;
        case 0x20: { uint16_t t=read16(PC); PC++; push(PC>>8); push(PC&0xFF); PC=t; cyc=6; break; }
        case 0x4C: PC=read16(PC); cyc=3; break;
        case 0x6C: { uint16_t p=read16(PC); uint16_t lo=cpu_read(p); uint16_t hi=cpu_read((p&0xFF00)|((p+1)&0xFF)); PC=lo|(hi<<8); cyc=5; break; }

        /* Flags */
        case 0x18: P&=~FLAG_C; break; case 0x38: P|=FLAG_C; break;
        case 0x58: P&=~FLAG_I; break; case 0x78: P|=FLAG_I; break;
        case 0xB8: P&=~FLAG_V; break; case 0xD8: P&=~FLAG_D; break;
        case 0xF8: P|=FLAG_D; break;
        case 0xEA: break;

        /* Stack / Transfers */
        case 0x48: push(A); cyc=3; break;
        case 0x68: A=pop(); set_zn(A); cyc=4; break;
        case 0x08: push(P|FLAG_B|FLAG_U); cyc=3; break;
        case 0x28: P=(pop()&~FLAG_B)|FLAG_U; cyc=4; break;
        case 0xAA: X=A; set_zn(X); break; case 0x8A: A=X; set_zn(A); break;
        case 0xA8: Y=A; set_zn(Y); break; case 0x98: A=Y; set_zn(A); break;
        case 0xBA: X=SP; set_zn(X); break; case 0x9A: SP=X; break;

        /* INC/DEC registers */
        case 0xE8: X++; set_zn(X); break; case 0xCA: X--; set_zn(X); break;
        case 0xC8: Y++; set_zn(Y); break; case 0x88: Y--; set_zn(Y); break;

        /* Branches */
        case 0x10: BRANCH(!(P&FLAG_N)); break;
        case 0x30: BRANCH( (P&FLAG_N)); break;
        case 0x50: BRANCH(!(P&FLAG_V)); break;
        case 0x70: BRANCH( (P&FLAG_V)); break;
        case 0x90: BRANCH(!(P&FLAG_C)); break;
        case 0xB0: BRANCH( (P&FLAG_C)); break;
        case 0xD0: BRANCH(!(P&FLAG_Z)); break;
        case 0xF0: BRANCH( (P&FLAG_Z)); break;

        /* LDA */
        case 0xA9: AM_IMM(); A=cpu_read(addr); set_zn(A); break;
        case 0xA5: AM_ZP();  A=cpu_read(addr); set_zn(A); break;
        case 0xB5: AM_ZPX(); A=cpu_read(addr); set_zn(A); break;
        case 0xAD: AM_ABS(); A=cpu_read(addr); set_zn(A); break;
        case 0xBD: AM_ABSX(1); A=cpu_read(addr); set_zn(A); break;
        case 0xB9: AM_ABSY(1); A=cpu_read(addr); set_zn(A); break;
        case 0xA1: AM_INDX(); A=cpu_read(addr); set_zn(A); break;
        case 0xB1: AM_INDY(1); A=cpu_read(addr); set_zn(A); break;

        /* LDX */
        case 0xA2: AM_IMM(); X=cpu_read(addr); set_zn(X); break;
        case 0xA6: AM_ZP();  X=cpu_read(addr); set_zn(X); break;
        case 0xB6: AM_ZPY(); X=cpu_read(addr); set_zn(X); break;
        case 0xAE: AM_ABS(); X=cpu_read(addr); set_zn(X); break;
        case 0xBE: AM_ABSY(1); X=cpu_read(addr); set_zn(X); break;

        /* LDY */
        case 0xA0: AM_IMM(); Y=cpu_read(addr); set_zn(Y); break;
        case 0xA4: AM_ZP();  Y=cpu_read(addr); set_zn(Y); break;
        case 0xB4: AM_ZPX(); Y=cpu_read(addr); set_zn(Y); break;
        case 0xAC: AM_ABS(); Y=cpu_read(addr); set_zn(Y); break;
        case 0xBC: AM_ABSX(1); Y=cpu_read(addr); set_zn(Y); break;

        /* STA / STX / STY */
        case 0x85: AM_ZP();  cpu_write(addr, A); break;
        case 0x95: AM_ZPX(); cpu_write(addr, A); break;
        case 0x8D: AM_ABS(); cpu_write(addr, A); break;
        case 0x9D: AM_ABSX(0); cyc++; cpu_write(addr, A); break;
        case 0x99: AM_ABSY(0); cyc++; cpu_write(addr, A); break;
        case 0x81: AM_INDX(); cpu_write(addr, A); break;
        case 0x91: AM_INDY(0); cyc++; cpu_write(addr, A); break;
        case 0x86: AM_ZP();  cpu_write(addr, X); break;
        case 0x96: AM_ZPY(); cpu_write(addr, X); break;
        case 0x8E: AM_ABS(); cpu_write(addr, X); break;
        case 0x84: AM_ZP();  cpu_write(addr, Y); break;
        case 0x94: AM_ZPX(); cpu_write(addr, Y); break;
        case 0x8C: AM_ABS(); cpu_write(addr, Y); break;

        /* ADC / SBC */
        case 0x69: AM_IMM(); adc(cpu_read(addr)); break;
        case 0x65: AM_ZP();  adc(cpu_read(addr)); break;
        case 0x75: AM_ZPX(); adc(cpu_read(addr)); break;
        case 0x6D: AM_ABS(); adc(cpu_read(addr)); break;
        case 0x7D: AM_ABSX(1); adc(cpu_read(addr)); break;
        case 0x79: AM_ABSY(1); adc(cpu_read(addr)); break;
        case 0x61: AM_INDX(); adc(cpu_read(addr)); break;
        case 0x71: AM_INDY(1); adc(cpu_read(addr)); break;

        case 0xE9: AM_IMM(); sbc(cpu_read(addr)); break;
        case 0xE5: AM_ZP();  sbc(cpu_read(addr)); break;
        case 0xF5: AM_ZPX(); sbc(cpu_read(addr)); break;
        case 0xED: AM_ABS(); sbc(cpu_read(addr)); break;
        case 0xFD: AM_ABSX(1); sbc(cpu_read(addr)); break;
        case 0xF9: AM_ABSY(1); sbc(cpu_read(addr)); break;
        case 0xE1: AM_INDX(); sbc(cpu_read(addr)); break;
        case 0xF1: AM_INDY(1); sbc(cpu_read(addr)); break;

        /* AND / ORA / EOR */
        case 0x29: AM_IMM(); A&=cpu_read(addr); set_zn(A); break;
        case 0x25: AM_ZP();  A&=cpu_read(addr); set_zn(A); break;
        case 0x35: AM_ZPX(); A&=cpu_read(addr); set_zn(A); break;
        case 0x2D: AM_ABS(); A&=cpu_read(addr); set_zn(A); break;
        case 0x3D: AM_ABSX(1); A&=cpu_read(addr); set_zn(A); break;
        case 0x39: AM_ABSY(1); A&=cpu_read(addr); set_zn(A); break;
        case 0x21: AM_INDX(); A&=cpu_read(addr); set_zn(A); break;
        case 0x31: AM_INDY(1); A&=cpu_read(addr); set_zn(A); break;

        case 0x09: AM_IMM(); A|=cpu_read(addr); set_zn(A); break;
        case 0x05: AM_ZP();  A|=cpu_read(addr); set_zn(A); break;
        case 0x15: AM_ZPX(); A|=cpu_read(addr); set_zn(A); break;
        case 0x0D: AM_ABS(); A|=cpu_read(addr); set_zn(A); break;
        case 0x1D: AM_ABSX(1); A|=cpu_read(addr); set_zn(A); break;
        case 0x19: AM_ABSY(1); A|=cpu_read(addr); set_zn(A); break;
        case 0x01: AM_INDX(); A|=cpu_read(addr); set_zn(A); break;
        case 0x11: AM_INDY(1); A|=cpu_read(addr); set_zn(A); break;

        case 0x49: AM_IMM(); A^=cpu_read(addr); set_zn(A); break;
        case 0x45: AM_ZP();  A^=cpu_read(addr); set_zn(A); break;
        case 0x55: AM_ZPX(); A^=cpu_read(addr); set_zn(A); break;
        case 0x4D: AM_ABS(); A^=cpu_read(addr); set_zn(A); break;
        case 0x5D: AM_ABSX(1); A^=cpu_read(addr); set_zn(A); break;
        case 0x59: AM_ABSY(1); A^=cpu_read(addr); set_zn(A); break;
        case 0x41: AM_INDX(); A^=cpu_read(addr); set_zn(A); break;
        case 0x51: AM_INDY(1); A^=cpu_read(addr); set_zn(A); break;

        /* CMP / CPX / CPY / BIT */
        case 0xC9: AM_IMM(); cmp_op(A, cpu_read(addr)); break;
        case 0xC5: AM_ZP();  cmp_op(A, cpu_read(addr)); break;
        case 0xD5: AM_ZPX(); cmp_op(A, cpu_read(addr)); break;
        case 0xCD: AM_ABS(); cmp_op(A, cpu_read(addr)); break;
        case 0xDD: AM_ABSX(1); cmp_op(A, cpu_read(addr)); break;
        case 0xD9: AM_ABSY(1); cmp_op(A, cpu_read(addr)); break;
        case 0xC1: AM_INDX(); cmp_op(A, cpu_read(addr)); break;
        case 0xD1: AM_INDY(1); cmp_op(A, cpu_read(addr)); break;

        case 0xE0: AM_IMM(); cmp_op(X, cpu_read(addr)); break;
        case 0xE4: AM_ZP();  cmp_op(X, cpu_read(addr)); break;
        case 0xEC: AM_ABS(); cmp_op(X, cpu_read(addr)); break;

        case 0xC0: AM_IMM(); cmp_op(Y, cpu_read(addr)); break;
        case 0xC4: AM_ZP();  cmp_op(Y, cpu_read(addr)); break;
        case 0xCC: AM_ABS(); cmp_op(Y, cpu_read(addr)); break;

        case 0x24: AM_ZP();  v=cpu_read(addr); P=(P&~(FLAG_Z|FLAG_V|FLAG_N))|((A&v)==0?FLAG_Z:0)|(v&0xC0); break;
        case 0x2C: AM_ABS(); v=cpu_read(addr); P=(P&~(FLAG_Z|FLAG_V|FLAG_N))|((A&v)==0?FLAG_Z:0)|(v&0xC0); break;

        /* INC / DEC memory */
        case 0xE6: AM_ZP();  cyc+=2; v=cpu_read(addr)+1; cpu_write(addr,v); set_zn(v); break;
        case 0xF6: AM_ZPX(); cyc+=2; v=cpu_read(addr)+1; cpu_write(addr,v); set_zn(v); break;
        case 0xEE: AM_ABS(); cyc+=2; v=cpu_read(addr)+1; cpu_write(addr,v); set_zn(v); break;
        case 0xFE: AM_ABSX(0); cyc+=3; v=cpu_read(addr)+1; cpu_write(addr,v); set_zn(v); break;

        case 0xC6: AM_ZP();  cyc+=2; v=cpu_read(addr)-1; cpu_write(addr,v); set_zn(v); break;
        case 0xD6: AM_ZPX(); cyc+=2; v=cpu_read(addr)-1; cpu_write(addr,v); set_zn(v); break;
        case 0xCE: AM_ABS(); cyc+=2; v=cpu_read(addr)-1; cpu_write(addr,v); set_zn(v); break;
        case 0xDE: AM_ABSX(0); cyc+=3; v=cpu_read(addr)-1; cpu_write(addr,v); set_zn(v); break;

        /* ASL / LSR / ROL / ROR */
        case 0x0A: P=(P&~FLAG_C)|((A&0x80)?FLAG_C:0); A<<=1; set_zn(A); break;
        case 0x06: AM_ZP();  cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v<<=1; cpu_write(addr,v); set_zn(v); break;
        case 0x16: AM_ZPX(); cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v<<=1; cpu_write(addr,v); set_zn(v); break;
        case 0x0E: AM_ABS(); cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v<<=1; cpu_write(addr,v); set_zn(v); break;
        case 0x1E: AM_ABSX(0); cyc+=3; v=cpu_read(addr); P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v<<=1; cpu_write(addr,v); set_zn(v); break;

        case 0x4A: P=(P&~FLAG_C)|(A&1); A>>=1; set_zn(A); break;
        case 0x46: AM_ZP();  cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|(v&1); v>>=1; cpu_write(addr,v); set_zn(v); break;
        case 0x56: AM_ZPX(); cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|(v&1); v>>=1; cpu_write(addr,v); set_zn(v); break;
        case 0x4E: AM_ABS(); cyc+=2; v=cpu_read(addr); P=(P&~FLAG_C)|(v&1); v>>=1; cpu_write(addr,v); set_zn(v); break;
        case 0x5E: AM_ABSX(0); cyc+=3; v=cpu_read(addr); P=(P&~FLAG_C)|(v&1); v>>=1; cpu_write(addr,v); set_zn(v); break;

        case 0x2A: { uint8_t c=P&FLAG_C; P=(P&~FLAG_C)|((A&0x80)?FLAG_C:0); A=(A<<1)|c; set_zn(A); break; }
        case 0x26: AM_ZP();  cyc+=2; v=cpu_read(addr); { uint8_t c=P&FLAG_C; P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v=(v<<1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x36: AM_ZPX(); cyc+=2; v=cpu_read(addr); { uint8_t c=P&FLAG_C; P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v=(v<<1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x2E: AM_ABS(); cyc+=2; v=cpu_read(addr); { uint8_t c=P&FLAG_C; P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v=(v<<1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x3E: AM_ABSX(0); cyc+=3; v=cpu_read(addr); { uint8_t c=P&FLAG_C; P=(P&~FLAG_C)|((v&0x80)?FLAG_C:0); v=(v<<1)|c; cpu_write(addr,v); set_zn(v); } break;

        case 0x6A: { uint8_t c=(P&FLAG_C)?0x80:0; P=(P&~FLAG_C)|(A&1); A=(A>>1)|c; set_zn(A); break; }
        case 0x66: AM_ZP();  cyc+=2; v=cpu_read(addr); { uint8_t c=(P&FLAG_C)?0x80:0; P=(P&~FLAG_C)|(v&1); v=(v>>1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x76: AM_ZPX(); cyc+=2; v=cpu_read(addr); { uint8_t c=(P&FLAG_C)?0x80:0; P=(P&~FLAG_C)|(v&1); v=(v>>1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x6E: AM_ABS(); cyc+=2; v=cpu_read(addr); { uint8_t c=(P&FLAG_C)?0x80:0; P=(P&~FLAG_C)|(v&1); v=(v>>1)|c; cpu_write(addr,v); set_zn(v); } break;
        case 0x7E: AM_ABSX(0); cyc+=3; v=cpu_read(addr); { uint8_t c=(P&FLAG_C)?0x80:0; P=(P&~FLAG_C)|(v&1); v=(v>>1)|c; cpu_write(addr,v); set_zn(v); } break;

        default:
            fprintf(stderr, "BAD OPCODE $%02X at PC=$%04X frame=%d\n", op, PC-1, frame_no);
            bad_opcode_count++;
            cyc = 2;
            break;
    }
    ppu_step(cyc);
    total_cycles += cyc;
    return cyc;
}

static void save_ppm(const char *path) {
    FILE *f = fopen(path, "wb");
    if (!f) { perror(path); return; }
    fprintf(f, "P6\n256 240\n255\n");
    for (int y = 0; y < 240; y++) {
        for (int x = 0; x < 256; x++) {
            fwrite(NES_PAL[fb[y][x] & 0x3F], 1, 3, f);
        }
    }
    fclose(f);
}

static void dump_nt_ascii(int nt_idx) {
    uint16_t base = nt_idx ? 0x0400 : 0x0000;
    printf("--- Nametable $%04X (frame %d) ---\n", 0x2000 + nt_idx * 0x400, frame_no);
    for (int r = 0; r < 30; r++) {
        char line[33];
        for (int c = 0; c < 32; c++) {
            uint8_t t = vram[base + r * 32 + c];
            line[c] = (t >= 0x20 && t <= 0x7E) ? (char)t : '.';
        }
        line[32] = '\0';
        printf("%02d: |%s|\n", r, line);
    }
}

/* Input script: array of (start_frame, end_frame, buttons_mask) */
typedef struct { int s, e; uint8_t mask; } InputEvt;
static InputEvt events[256];
static int num_events = 0;

/* Dump frames: array of (frame, path) */
typedef struct { int f; char path[256]; } DumpEvt;
static DumpEvt dumps[64];
static int num_dumps = 0;

static uint8_t parse_buttons(const char *s) {
    uint8_t m = 0;
    /* Controller read shift order in input.s:
       rol pad1 shifts bit0=Right, bit1=Left, bit2=Down, bit3=Up, bit4=Start, bit5=Select, bit6=B, bit7=A
       Wait: input.s shifts first read (A) into bit7 -> ... -> last read (Right) into bit0.
       And NES controller serial shifts out A first, then B, Select, Start, Up, Down, Left, Right! */
    if (strchr(s, 'A')) m |= 0x01;
    if (strchr(s, 'B')) m |= 0x02;
    if (strchr(s, 's')) m |= 0x04; /* select */
    if (strchr(s, 'S')) m |= 0x08; /* start */
    if (strchr(s, 'U')) m |= 0x10;
    if (strchr(s, 'D')) m |= 0x20;
    if (strchr(s, 'L')) m |= 0x40;
    if (strchr(s, 'R')) m |= 0x80;
    return m;
}

static int load_rom(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); return 0; }
    uint8_t hdr[16];
    if (fread(hdr, 1, 16, f) != 16) return 0;
    if (memcmp(hdr, "NES\x1a", 4) != 0) return 0;
    int prg_n = hdr[4];
    int chr_n = hdr[5];
    mirror_vert = (hdr[6] & 1) ? 1 : 0;
    size_t prg_sz = prg_n * 16384;
    if (prg_sz > sizeof(prg)) prg_sz = sizeof(prg);
    if (fread(prg, 1, prg_sz, f) != prg_sz) return 0;
    prg_mask = (prg_n == 1) ? 0x3FFF : 0x7FFF;
    if (chr_n > 0) {
        if (fread(chr, 1, 8192, f) != 8192) return 0;
    }
    fclose(f);
    return 1;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "Usage: %s <rom.nes> [--frames N] [--input S-E:MASK] [--dump F:out.ppm] [--nt0] [--nt1] [--ram ADDR[,ADDR...]]\n", argv[0]);
        return 1;
    }
    if (!load_rom(argv[1])) {
        fprintf(stderr, "Failed to load ROM: %s\n", argv[1]);
        return 1;
    }
    int max_frames = 120;
    int print_nt0 = 0, print_nt1 = 0;
    int ram_addrs[32], num_ram = 0;

    for (int i = 2; i < argc; i++) {
        if (!strcmp(argv[i], "--frames") && i + 1 < argc) {
            max_frames = atoi(argv[++i]);
        } else if (!strcmp(argv[i], "--input") && i + 1 < argc) {
            int s, e; char b[32];
            if (sscanf(argv[++i], "%d-%d:%31s", &s, &e, b) == 3 && num_events < 256) {
                events[num_events++] = (InputEvt){s, e, parse_buttons(b)};
            }
        } else if (!strcmp(argv[i], "--dump") && i + 1 < argc) {
            int fno; char p[256];
            if (sscanf(argv[++i], "%d:%255s", &fno, p) == 2 && num_dumps < 64) {
                dumps[num_dumps].f = fno;
                strncpy(dumps[num_dumps].path, p, 255);
                num_dumps++;
            }
        } else if (!strcmp(argv[i], "--nt0")) {
            print_nt0 = 1;
        } else if (!strcmp(argv[i], "--nt1")) {
            print_nt1 = 1;
        } else if (!strcmp(argv[i], "--ram") && i + 1 < argc) {
            char *tok = strtok(argv[++i], ",");
            while (tok && num_ram < 32) {
                ram_addrs[num_ram++] = (int)strtol(tok, NULL, 16);
                tok = strtok(NULL, ",");
            }
        }
    }

    SP = 0xFD;
    P = FLAG_I | FLAG_U;
    PC = read16(0xFFFC);

    int last_frame = -1;
    while (frame_no < max_frames) {
        if (frame_no != last_frame) {
            last_frame = frame_no;
            uint8_t m = 0;
            for (int i = 0; i < num_events; i++) {
                if (frame_no >= events[i].s && frame_no <= events[i].e) m |= events[i].mask;
            }
            pad1_state = m;
            for (int i = 0; i < num_dumps; i++) {
                if (dumps[i].f == frame_no) {
                    save_ppm(dumps[i].path);
                    printf("DUMP frame=%d -> %s (spr0_hit=%d line=%d split_v=$%04X)\n",
                           frame_no, dumps[i].path, sprite0_hits_this_frame, sprite0_hit_line, last_split_v);
                }
            }
        }
        cpu_step();
        if (bad_opcode_count > 10) break;
    }

    printf("SIM DONE: frames=%d cycles=%lld bad_opcodes=%d max_stack=%lld\n",
           frame_no, (long long)total_cycles, bad_opcode_count, (long long)max_stack_depth);
    printf("APU writes: p1=%d p2=%d tri=%d noise=%d | spr0_hits_total=%d last_split_v=$%04X\n",
           apu_p1_writes, apu_p2_writes, apu_tri_writes, apu_noise_writes, sprite0_hits_total, last_split_v);
    if (num_ram > 0) {
        printf("RAM:");
        for (int i = 0; i < num_ram; i++) {
            int a = ram_addrs[i] & 0x7FF;
            printf(" $%04X=%02X", a, ram[a]);
        }
        printf("\n");
    }
    if (print_nt0) dump_nt_ascii(0);
    if (print_nt1) dump_nt_ascii(1);
    return bad_opcode_count ? 1 : 0;
}
