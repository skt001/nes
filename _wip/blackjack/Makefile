SRC_DIR   = src
BUILD_DIR = build
CFG       = nrom256.cfg
TARGET    = $(BUILD_DIR)/blackjack.nes
MESEN     = Mesen.exe

SOURCES = $(wildcard $(SRC_DIR)/*.s)
OBJECTS = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.o,$(SOURCES))
DEPS    = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.d,$(SOURCES))

CA65 = ca65
LD65 = ld65
CA65FLAGS = -I $(SRC_DIR) -g

all: $(TARGET) $(BUILD_DIR)/blackjack.mlb

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s | $(BUILD_DIR)
	$(CA65) $(CA65FLAGS) -l $(BUILD_DIR)/$*.lst --create-dep $(BUILD_DIR)/$*.d -o $@ $<

-include $(DEPS)

$(TARGET): $(OBJECTS) $(CFG)
	$(LD65) -C $(CFG) -o $(TARGET) $(OBJECTS) \
		-m $(BUILD_DIR)/blackjack.map -vm \
		--dbgfile $(BUILD_DIR)/blackjack.dbg \
		-Ln $(BUILD_DIR)/blackjack.vice.lbl

$(BUILD_DIR)/blackjack.mlb: $(TARGET)
	python3 tools/dbg_to_mlb.py $(BUILD_DIR)/blackjack.dbg $(BUILD_DIR)/blackjack.mlb

run: $(TARGET)
	$(MESEN) $(TARGET)

clean:
	rm -rf $(BUILD_DIR) && find . -name "*:Zone.Identifier" -type f -delete -print

verify: $(TARGET)
	python3 debug/verify_rom.py $(TARGET) --map $(BUILD_DIR)/blackjack.map

.PHONY: all clean run verify
