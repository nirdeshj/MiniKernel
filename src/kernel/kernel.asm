BITS 16
ORG 0x8000               ; loaded by bootloader at physical 0x8000

start:
    CLI
    MOV AX, 0
    MOV DS, AX
    MOV ES, AX
    MOV SS, AX
    MOV SP, 0x7C00
    STI

    MOV [boot_drive], DL  ; save drive number

    MOV SI, kernel_msg
    CALL print_string

    ; ---- Load shell from disk ----
    ; Shell is stored at sector 4 (LBA 3)
    ; because kernel occupies sectors 1 and 2 (LBA 1 & 2).
    MOV AX, 0x1000
    MOV ES, AX
    MOV BX, 0x0000

    MOV AH, 0x02
    MOV AL, 8             ; read 8 sectors (4096 bytes) – plenty for shell
    MOV CH, 0
    MOV DH, 0
    MOV CL, 4             ; sector 4 (LBA 3)
    MOV DL, [boot_drive]
    INT 13H
    JC  disk_error

    MOV SI, loaded_msg
    CALL print_string

    ; ---- Transfer control to shell ----
    JMP 0x1000:0x0000

disk_error:
    MOV SI, error_msg
    CALL print_string
hang:
    JMP hang

print_string:
    LODSB
    OR AL, AL
    JZ .done
    MOV AH, 0x0E
    INT 0x10
    JMP print_string
.done:
    RET

kernel_msg  db 'Kernel: loading shell...', 0x0D, 0x0A, 0
loaded_msg  db 'Kernel: shell loaded, jumping...', 0x0D, 0x0A, 0
error_msg   db 'Kernel: disk read error!', 0x0D, 0x0A, 0
boot_drive  db 0

; Pad kernel to exactly 1024 bytes (2 sectors)
TIMES 1024 - ($ - $$) DB 0