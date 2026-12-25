SRC_DIR         = src
ROGUE_SRC_DIR   = src_rogue
DUNGEON_SRC_DIR = src_dungeon
BUILD_DIR       = build
COMMON_OBJ_DIR  = $(BUILD_DIR)/common
ROGUE_OBJ_DIR   = $(BUILD_DIR)/rogue
DUNGEON_OBJ_DIR = $(BUILD_DIR)/dungeon
CFG             = nrom256.cfg
MESEN           = Mesen.exe

ROGUE_TARGET    = $(BUILD_DIR)/rogue.nes
DUNGEON_TARGET  = $(BUILD_DIR)/dungeon.nes

# 共通ソース (rogue.s は差分 .inc を読み込むためターゲット別にコンパイルする)
COMMON_SOURCES  = $(filter-out $(SRC_DIR)/rogue.s,$(wildcard $(SRC_DIR)/*.s))
COMMON_OBJECTS  = $(patsubst $(SRC_DIR)/%.s,$(COMMON_OBJ_DIR)/%.o,$(COMMON_SOURCES))
COMMON_DEPS     = $(patsubst $(SRC_DIR)/%.s,$(COMMON_OBJ_DIR)/%.d,$(COMMON_SOURCES))

# ターゲット別ソース (draw.s, state_rogue.s + rogue.s)
ROGUE_VAR_SRCS  = $(wildcard $(ROGUE_SRC_DIR)/*.s)
ROGUE_OBJECTS   = $(patsubst $(ROGUE_SRC_DIR)/%.s,$(ROGUE_OBJ_DIR)/%.o,$(ROGUE_VAR_SRCS)) $(ROGUE_OBJ_DIR)/rogue.o
ROGUE_DEPS      = $(patsubst $(ROGUE_SRC_DIR)/%.s,$(ROGUE_OBJ_DIR)/%.d,$(ROGUE_VAR_SRCS)) $(ROGUE_OBJ_DIR)/rogue.d

DUNGEON_VAR_SRCS = $(wildcard $(DUNGEON_SRC_DIR)/*.s)
DUNGEON_OBJECTS  = $(patsubst $(DUNGEON_SRC_DIR)/%.s,$(DUNGEON_OBJ_DIR)/%.o,$(DUNGEON_VAR_SRCS)) $(DUNGEON_OBJ_DIR)/rogue.o
DUNGEON_DEPS     = $(patsubst $(DUNGEON_SRC_DIR)/%.s,$(DUNGEON_OBJ_DIR)/%.d,$(DUNGEON_VAR_SRCS)) $(DUNGEON_OBJ_DIR)/rogue.d

CA65 = $(if $(wildcard ../../../.tools/cc65/bin/ca65),../../../.tools/cc65/bin/ca65,ca65)
LD65 = $(if $(wildcard ../../../.tools/cc65/bin/ld65),../../../.tools/cc65/bin/ld65,ld65)
CA65FLAGS         = -I $(SRC_DIR) -g
ROGUE_CA65FLAGS   = -I $(SRC_DIR) -I $(ROGUE_SRC_DIR) -g
DUNGEON_CA65FLAGS = -I $(SRC_DIR) -I $(DUNGEON_SRC_DIR) -D VIEW_3D=1 -g

all: rogue dungeon

rogue: $(ROGUE_TARGET) $(BUILD_DIR)/rogue.mlb

dungeon: $(DUNGEON_TARGET) $(BUILD_DIR)/dungeon.mlb

$(COMMON_OBJ_DIR) $(ROGUE_OBJ_DIR) $(DUNGEON_OBJ_DIR):
	mkdir -p $@

# 共通オブジェクト (1回だけコンパイルして両ROMで共有)
$(COMMON_OBJ_DIR)/%.o: $(SRC_DIR)/%.s | $(COMMON_OBJ_DIR)
	$(CA65) $(CA65FLAGS) -l $(COMMON_OBJ_DIR)/$*.lst --create-dep $(COMMON_OBJ_DIR)/$*.d -o $@ $<

# rogue (2D見下ろし) 差分オブジェクト
$(ROGUE_OBJ_DIR)/%.o: $(ROGUE_SRC_DIR)/%.s | $(ROGUE_OBJ_DIR)
	$(CA65) $(ROGUE_CA65FLAGS) -l $(ROGUE_OBJ_DIR)/$*.lst --create-dep $(ROGUE_OBJ_DIR)/$*.d -o $@ $<

$(ROGUE_OBJ_DIR)/rogue.o: $(SRC_DIR)/rogue.s | $(ROGUE_OBJ_DIR)
	$(CA65) $(ROGUE_CA65FLAGS) -l $(ROGUE_OBJ_DIR)/rogue.lst --create-dep $(ROGUE_OBJ_DIR)/rogue.d -o $@ $<

# dungeon (3D一人称) 差分オブジェクト
$(DUNGEON_OBJ_DIR)/%.o: $(DUNGEON_SRC_DIR)/%.s | $(DUNGEON_OBJ_DIR)
	$(CA65) $(DUNGEON_CA65FLAGS) -l $(DUNGEON_OBJ_DIR)/$*.lst --create-dep $(DUNGEON_OBJ_DIR)/$*.d -o $@ $<

$(DUNGEON_OBJ_DIR)/rogue.o: $(SRC_DIR)/rogue.s | $(DUNGEON_OBJ_DIR)
	$(CA65) $(DUNGEON_CA65FLAGS) -l $(DUNGEON_OBJ_DIR)/rogue.lst --create-dep $(DUNGEON_OBJ_DIR)/rogue.d -o $@ $<

-include $(COMMON_DEPS) $(ROGUE_DEPS) $(DUNGEON_DEPS)

$(ROGUE_TARGET): $(COMMON_OBJECTS) $(ROGUE_OBJECTS) $(CFG)
	$(LD65) -C $(CFG) -o $(ROGUE_TARGET) $(COMMON_OBJECTS) $(ROGUE_OBJECTS) \
		-m $(BUILD_DIR)/rogue.map -vm \
		--dbgfile $(BUILD_DIR)/rogue.dbg \
		-Ln $(BUILD_DIR)/rogue.vice.lbl

$(BUILD_DIR)/rogue.mlb: $(ROGUE_TARGET)
	python3 tools/dbg_to_mlb.py $(BUILD_DIR)/rogue.dbg $(BUILD_DIR)/rogue.mlb

$(DUNGEON_TARGET): $(COMMON_OBJECTS) $(DUNGEON_OBJECTS) $(CFG)
	$(LD65) -C $(CFG) -o $(DUNGEON_TARGET) $(COMMON_OBJECTS) $(DUNGEON_OBJECTS) \
		-m $(BUILD_DIR)/dungeon.map -vm \
		--dbgfile $(BUILD_DIR)/dungeon.dbg \
		-Ln $(BUILD_DIR)/dungeon.vice.lbl

$(BUILD_DIR)/dungeon.mlb: $(DUNGEON_TARGET)
	python3 tools/dbg_to_mlb.py $(BUILD_DIR)/dungeon.dbg $(BUILD_DIR)/dungeon.mlb

run-rogue: $(ROGUE_TARGET)
	$(MESEN) $(ROGUE_TARGET)

run-dungeon: $(DUNGEON_TARGET)
	$(MESEN) $(DUNGEON_TARGET)

clean:
	rm -rf $(BUILD_DIR) && find . -name "*:Zone.Identifier" -type f -delete -print

verify: $(ROGUE_TARGET) $(DUNGEON_TARGET)
	python3 debug/verify_rom.py $(ROGUE_TARGET) --map $(BUILD_DIR)/rogue.map
	python3 debug/verify_rom.py $(DUNGEON_TARGET) --map $(BUILD_DIR)/dungeon.map

.PHONY: all rogue dungeon clean run-rogue run-dungeon verify
