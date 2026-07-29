BITS 16
ORG 0x7C00 ; the starting point of bootloader code is 7C00h so main starts from 7C00
; there is no DOS so handle I/O using BIOS interrupts



main:
    MOV [boot_drive], DL ; drive number of boot device is saved into DL when loaded
    CLI
    MOV AX, 0
    MOV DS, AX
    MOV ES, AX ; 8086/x86 architecture, segment registers cannot be loaded with an immediate value
    MOV SS, AX
    MOV SP, 7C00H
    STI

    MOV CX, len
    MOV SI, msg  ; in nasm [] for value just variable name for address

    CALL print_msg
    CALL load_kernel

    JMP 0000:8000H

hlt:
    JMP hlt


print_msg:

label:
    MOV AL, [SI]
    MOV AH, 0EH
    INT 10H
    INC SI
    LOOP label
    RET

load_kernel:

    XOR AX, AX
    MOV ES, AX
    MOV AH, 02H
    MOV AL, 2
    MOV CH, 0
    MOV CL, 2
    MOV DH, 0
    MOV DL, [boot_drive] ;DL = drive number (0=A:, 1=2nd floppy, 80h=drive 0, 81h=drive 1)
	                        ;ES:BX = pointer to buffer
    MOV BX, 8000H
    INT 13H
    JC disk_error          ; Carry Flag = error

    RET
disk_error:
    JMP $




msg DB 'Hello from boot!', 0DH, 0AH, 0
len equ $ - msg
boot_drive DB 0

TIMES 510-($-$$) DB 0
DW 0AA55H



; NASM labels do not need to be declared before use because the assembler
; makes multiple passes and resolves label addresses later.
;
; Example:
;     JMP somewhere
;
; somewhere:
;     HLT
;
; This works because NASM finds the label in a later pass.
;
; The problem in a bootloader is not declaration order, but execution order.
;
; The CPU does not understand labels. It only sees raw bytes.
;
; BIOS loads the first sector into memory at 0x7C00 and jumps directly there.
; Therefore, the first byte of the file must be executable code.
;
; If the file starts with:
;
;     msg DB 'Hello from boot'
;
; then the binary starts with ASCII bytes:
;
;     0x7C00 -> 'H' (0x48)
;     0x7C01 -> 'e' (0x65)
;     0x7C02 -> 'l' (0x6C)
;
; The CPU tries to interpret these bytes as instructions, not text,
; causing incorrect execution.
;
; Therefore, bootloader structure should be:
;
;     code first   ; CPU starts here
;     data later   ; strings/variables
;
; BIOS does not search for "main". It simply starts executing at 0x7C00.