BITS 16
ORG 0x0000

start:
    CLI
    MOV AX, 0x1000
    MOV DS, AX
    MOV ES, AX
    MOV SS, AX
    MOV SP, 0x9000
    STI

    MOV SI, welcome_msg
    CALL print_string

main_loop:
    MOV SI, prompt
    CALL print_string

    MOV DI, input_buf
    CALL read_line

    MOV SI, input_buf
    CALL parse_cmd

    JMP main_loop

; ------------------------------------------------------------
print_string:
    LODSB
    OR AL, AL
    JZ .done
    MOV AH, 0x0E
    INT 0x10
    JMP print_string
.done:
    RET

print_char:
    MOV AH, 0x0E
    INT 0x10
    RET

read_line:
    PUSH BX
    PUSH AX
    XOR BX, BX
.loop:
    MOV AH, 0x00
    INT 0x16
    CMP AL, 0x0D
    JE .enter
    CMP AL, 0x08
    JE .backspace
    CMP BX, 63
    JE .loop
    MOV [DI+BX], AL
    INC BX
    MOV AH, 0x0E
    INT 0x10
    JMP .loop
.backspace:
    TEST BX, BX
    JZ .loop
    DEC BX
    MOV AH, 0x0E
    MOV AL, 0x08
    INT 0x10
    MOV AL, ' '
    INT 0x10
    MOV AL, 0x08
    INT 0x10
    JMP .loop
.enter:
    MOV BYTE [DI+BX], 0
    MOV AH, 0x0E
    MOV AL, 0x0D
    INT 0x10
    MOV AL, 0x0A
    INT 0x10
    POP AX
    POP BX
    RET

parse_cmd:
    CALL skip_spaces

    MOV DI, cmd_datetime_str
    CALL strcmp
    JC .do_datetime

    MOV DI, cmd_whoami_str
    CALL strcmp
    JC .do_whoami

    MOV DI, cmd_calc_str
    CALL strcmp
    JC .do_calc

    MOV SI, unknown_msg
    CALL print_string
    RET

.do_datetime:
    CALL cmd_datetime
    RET
.do_whoami:
    CALL cmd_whoami
    RET
.do_calc:
    CALL cmd_calc
    RET

; ------------------------------------------------------------
; strcmp – compare command name up to space or null
; SI = input, DI = command string
; CF=1 if match, CF=0 otherwise
; ------------------------------------------------------------
strcmp:
    PUSH SI
    PUSH DI
    PUSH BX
.loop:
    MOV BL, [SI]
    CMP BL, ' '
    JE .check_end
    CMP BL, [DI]
    JNE .no_match
    CMP BL, 0
    JE .match
    INC SI
    INC DI
    JMP .loop
.check_end:
    CMP BYTE [DI], 0
    JE .match
    JMP .no_match
.no_match:
    CLC
    POP BX
    POP DI
    POP SI
    RET
.match:
    STC
    POP BX
    POP DI
    POP SI
    RET

skip_spaces:
.loop:
    CMP BYTE [SI], ' '
    JNE .done
    INC SI
    JMP .loop
.done:
    RET

; ------------------------------------------------------------
; cmd_whoami
; ------------------------------------------------------------
cmd_whoami:
    MOV SI, whoami_output
    CALL print_string
    RET

; ------------------------------------------------------------
; cmd_datetime – reads RTC and prints date/time
; ------------------------------------------------------------
cmd_datetime:
    MOV SI, date_prefix
    CALL print_string

    ; Year (20xx)
    MOV AL, 0x09
    OUT 0x70, AL
    IN AL, 0x71
    MOV AL, '2'
    CALL print_char
    MOV AL, '0'
    CALL print_char
    CALL print_bcd

    MOV AL, '-'
    CALL print_char

    ; Month
    MOV AL, 0x08
    OUT 0x70, AL
    IN AL, 0x71
    CALL print_bcd

    MOV AL, '-'
    CALL print_char

    ; Day
    MOV AL, 0x07
    OUT 0x70, AL
    IN AL, 0x71
    CALL print_bcd

    MOV AL, ' '
    CALL print_char

    ; Hour
    MOV AL, 0x04
    OUT 0x70, AL
    IN AL, 0x71
    CALL print_bcd

    MOV AL, ':'
    CALL print_char

    ; Minute
    MOV AL, 0x02
    OUT 0x70, AL
    IN AL, 0x71
    CALL print_bcd

    MOV AL, ':'
    CALL print_char

    ; Second
    MOV AL, 0x00
    OUT 0x70, AL
    IN AL, 0x71
    CALL print_bcd

    MOV SI, newline
    CALL print_string
    RET

; ------------------------------------------------------------
; print_bcd – prints AL as two BCD digits
; ------------------------------------------------------------
print_bcd:
    PUSH AX
    MOV BL, AL
    SHR AL, 4
    ADD AL, 0x30
    CALL print_char
    MOV AL, BL
    AND AL, 0x0F
    ADD AL, 0x30
    CALL print_char
    POP AX
    RET

; ------------------------------------------------------------
; atoi – SI → signed integer in AX
; ------------------------------------------------------------
atoi:
    PUSH BX
    PUSH CX
    XOR AX, AX
    MOV BX, 10
    XOR CX, CX

    CMP BYTE [SI], '-'
    JNE .loop
    MOV CX, 1
    INC SI
.loop:
    MOV DL, [SI]
    CMP DL, 0
    JE .done
    CMP DL, ' '
    JE .done
    CMP DL, '+'
    JE .done
    CMP DL, '-'
    JE .done
    CMP DL, '*'
    JE .done
    CMP DL, '/'
    JE .done
    SUB DL, 0x30
    PUSH DX            ; MUL clobbers DX, so save the digit first
    MUL BX
    POP DX             ; restore digit into DL
    ADD AL, DL
    ADC AH, 0
    INC SI
    JMP .loop
.done:
    CMP CX, 1
    JNE .positive
    NEG AX
.positive:
    POP CX
    POP BX
    RET

; ------------------------------------------------------------
; itoa – AX → print decimal string
; ------------------------------------------------------------
itoa:
    PUSH BX
    MOV SI, .buffer
    ADD SI, 31
    MOV BYTE [SI], 0
    DEC SI

    XOR BX, BX          ; BX = 1 means negative
    CMP AX, 0
    JGE .check_zero
    MOV BX, 1
    NEG AX
.check_zero:
    CMP AX, 0
    JNE .convert
    MOV BYTE [SI], '0'
    DEC SI
    JMP .sign
.convert:
    PUSH CX
    MOV CX, 10
.loop:
    XOR DX, DX
    DIV CX
    ADD DL, 0x30
    MOV [SI], DL
    DEC SI
    CMP AX, 0
    JNE .loop
    POP CX
.sign:
    CMP BX, 1
    JNE .print
    MOV BYTE [SI], '-'
    DEC SI
.print:
    INC SI
    POP BX
    CALL print_string
    RET
.buffer TIMES 32 DB 0

cmd_calc:
    MOV SI, input_buf
    CALL skip_spaces

.skip_calc:
    CMP BYTE [SI], ' '
    JE .calc_skipped
    CMP BYTE [SI], 0
    JE .error
    INC SI
    JMP .skip_calc
.calc_skipped:
    INC SI
    CALL skip_spaces

    CALL atoi          ; parse first number
    PUSH AX

    CALL skip_spaces
    CMP BYTE [SI], 0
    JE .error
    MOV DH, [SI]       ; operator saved in DH
    INC SI
    CALL skip_spaces

    PUSH DX            ; atoi's MUL BX clobbers DX, so save operator first
    CALL atoi          ; parse second number
    POP DX             ; restore operator into DH
    MOV BX, AX         ; BX = second number
    POP AX             ; AX = first number

    CMP DH, '+'
    JE .add
    CMP DH, '-'
    JE .sub
    CMP DH, '*'
    JE .mul
    CMP DH, '/'
    JE .div

.error:
    MOV SI, calc_error_msg
    CALL print_string
    RET

.add:
    ADD AX, BX
    JMP .print_result
.sub:
    SUB AX, BX
    JMP .print_result
.mul:
    IMUL BX
    JMP .print_result
.div:
    CMP BX, 0
    JE .error
    XOR DX, DX
    IDIV BX
    JMP .print_result

.print_result:
    CALL itoa
    MOV SI, newline
    CALL print_string
    RET

; ------------------------------------------------------------
; Data
; ------------------------------------------------------------
welcome_msg    db 'Simple Shell v1.0', 0x0D, 0x0A, 0
prompt         db 'shell> ', 0
unknown_msg    db 'Unknown command', 0x0D, 0x0A, 0
whoami_output  db 'root', 0x0D, 0x0A, 0
date_prefix    db 'Date: ', 0
newline        db 0x0D, 0x0A, 0
calc_error_msg db 'Invalid calc usage or division by zero', 0x0D, 0x0A, 0

cmd_datetime_str db 'datetime', 0
cmd_whoami_str   db 'whoami', 0
cmd_calc_str     db 'calc', 0

input_buf TIMES 64 DB 0

; Pad shell to exactly 4096 bytes (8 sectors) to match kernel's read size
TIMES 4096 - ($ - $$) DB 0