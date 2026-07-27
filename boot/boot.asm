BITS 16
ORG 0x7C00
; there is no DOS so handle I/O using BIOS interrupts



main:
    MOV CL, len
    MOV CH, 0
    MOV SI, msg  ; in nasm [] for value just variable name for address


 label:   MOV AL, [SI]
    MOV AH, 0EH
    INT 10H
    INC SI
    LOOP label

    HLT

hlt: 
    JMP hlt 


msg DB 'Hello from boot'
len equ $ - msg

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