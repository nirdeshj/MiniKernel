ASM = nasm

SRC_DIR = src
BUILD_DIR = build

#A BIOS does not load random .bin files.
# It expects a disk.
#The .img file represents an entire disk.


#raw disk image
#Sector 1 -> bootloader
#Sector 2 -> kernel

$(BUILD_DIR)/main.img: $(BUILD_DIR)/bootloader.bin $(BUILD_DIR)/kernel.bin
	dd if=/dev/zero of=$(BUILD_DIR)/main.img bs=512 count=2880
	dd if=$(BUILD_DIR)/bootloader.bin of=$(BUILD_DIR)/main.img conv=notrunc
	dd if=$(BUILD_DIR)/kernel.bin of=$(BUILD_DIR)/main.img bs=512 seek=1 conv=notrunc


#bootloader
#make bootloader garexi build/bootloader.bin banauxa using the rule:
#build/bootloader.bin:
#	nasm src/bootloader/boot.asm -f bin -o $build/boot.bin

bootloader: $(BUILD_DIR)/bootloader.bin

$(BUILD_DIR)/bootloader.bin:
	$(ASM) $(SRC_DIR)/bootloader/boot.asm -f bin -o $(BUILD_DIR)/bootloader.bin


#kernel

kernel: $(BUILD_DIR)/kernel.bin

$(BUILD_DIR)/kernel.bin:
	$(ASM) $(SRC_DIR)/kernel/main.asm -f bin -o $(BUILD_DIR)/kernel.bin



run: $(BUILD_DIR)/main.img
	qemu-system-x86_64 -drive format=raw,file=$(BUILD_DIR)/main.img


clean:
	rm -f $(BUILD_DIR)/*