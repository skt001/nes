NAME      = glyph_breaker
SRC_DIR   = src
BUILD_DIR = build
CFG       = nrom256.cfg
TARGET    = $(BUILD_DIR)/$(NAME).nes
MESEN     = Mesen.exe

SOURCES = $(wildcard $(SRC_DIR)/*.s)
OBJECTS = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.o,$(SOURCES))
DEPS    = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.d,$(SOURCES))

CA65 = ca65
LD65 = ld65
CA65FLAGS = -I $(SRC_DIR) -g

all: $(TARGET) $(BUILD_DIR)/$(NAME).mlb

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s | $(BUILD_DIR)
	$(CA65) $(CA65FLAGS) -l $(BUILD_DIR)/$*.lst --create-dep $(BUILD_DIR)/$*.d -o $@ $<

-include $(DEPS)

$(TARGET): $(OBJECTS) $(CFG)
	$(LD65) -C $(CFG) -o $(TARGET) $(OBJECTS) \
		-m $(BUILD_DIR)/$(NAME).map -vm \
		--dbgfile $(BUILD_DIR)/$(NAME).dbg \
		-Ln $(BUILD_DIR)/$(NAME).vice.lbl

$(BUILD_DIR)/$(NAME).mlb: $(TARGET)
	python3 tools/dbg_to_mlb.py $(BUILD_DIR)/$(NAME).dbg $(BUILD_DIR)/$(NAME).mlb

run: $(TARGET)
	$(MESEN) $(TARGET)

clean:
	rm -rf $(BUILD_DIR) && find . -name "*:Zone.Identifier" -type f -delete -print

verify: $(TARGET)
	python3 debug/verify_rom.py $(TARGET) --map $(BUILD_DIR)/$(NAME).map

.PHONY: all clean run verify
