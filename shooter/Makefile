SRC_DIR   = src
BUILD_DIR = build
CFG       = nrom256.cfg
TARGET    = $(BUILD_DIR)/shooter.nes
MESEN     = Mesen.exe

SOURCES = $(wildcard $(SRC_DIR)/*.s)
OBJECTS = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.o,$(SOURCES))
DEPS    = $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.d,$(SOURCES))

CA65 = $(if $(wildcard ../.tools/cc65/bin/ca65),../.tools/cc65/bin/ca65,ca65)
LD65 = $(if $(wildcard ../.tools/cc65/bin/ld65),../.tools/cc65/bin/ld65,ld65)
CA65FLAGS = -I $(SRC_DIR) -g

all: $(TARGET) $(BUILD_DIR)/shooter.mlb

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s | $(BUILD_DIR)
	$(CA65) $(CA65FLAGS) -l $(BUILD_DIR)/$*.lst --create-dep $(BUILD_DIR)/$*.d -o $@ $<

-include $(DEPS)

$(TARGET): $(OBJECTS) $(CFG)
	$(LD65) -C $(CFG) -o $(TARGET) $(OBJECTS) \
		-m $(BUILD_DIR)/shooter.map -vm \
		--dbgfile $(BUILD_DIR)/shooter.dbg \
		-Ln $(BUILD_DIR)/shooter.vice.lbl

$(BUILD_DIR)/shooter.mlb: $(TARGET)
	python3 tools/dbg_to_mlb.py $(BUILD_DIR)/shooter.dbg $(BUILD_DIR)/shooter.mlb

verify: $(TARGET)
	python3 debug/verify_rom.py $(TARGET) --map $(BUILD_DIR)/shooter.map

run: $(TARGET)
	$(MESEN) $(TARGET)

clean:
	rm -rf $(BUILD_DIR) && find . -name "*:Zone.Identifier" -type f -delete -print

.PHONY: all clean run verify
