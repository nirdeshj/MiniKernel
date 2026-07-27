ASM = nasm

SRC_DIR = boot
BUILD_DIR = build

$(BUILD_DIR)/main.img: $(BUILD_DIR)/main.bin #A BIOS does not load random .bin files.
# It expects a disk. 
#The .img file represents an entire disk.
	cp $(BUILD_DIR)/main.bin $(BUILD_DIR)/main.img
	truncate -s 1440k $(BUILD_DIR)/main.img

$(BUILD_DIR)/main.bin: $(SRC_DIR)/boot.asm
	$(ASM) $(SRC_DIR)/boot.asm -f bin -o $(BUILD_DIR)/main.bin


run: $(BUILD_DIR)/main.img
	qemu-system-x86_64 -drive format=raw,file=$(BUILD_DIR)/main.img

clean:
	rm -f $(BUILD_DIR)/*