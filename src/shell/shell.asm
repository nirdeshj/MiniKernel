BITS 16
ORG 0000H

start:
    CLI
    MOV AX, 1000H
    MOV DS, AX
    MOV ES, AX
    MOV SS, AX
    MOV SP, 9000H
    STI

    MOV SI, welcome_msg
    CALL print_string

main_loop:
    CALL print_prompt

    MOV DI, input_buf
    CALL read_line

    MOV SI, input_buf
    CALL parse_cmd

    JMP main_loop


print_string:
    LODSB
    OR AL, AL
    JZ .done
    MOV AH, 0EH
    INT 10H
    JMP print_string
.done:
    RET

print_char:
    MOV AH, 0EH
    INT 10H
    RET

read_line:
    PUSH BX
    PUSH AX
    XOR BX, BX
.loop:
    MOV AH, 00H     ; to read a single character
    INT 16H         ; read the single character
    CMP AL, 0DH
    JE .enter
    CMP AL, 08H
    JE .backspace
    CMP BX, 63
    JE .loop
    MOV [DI+BX], AL
    INC BX
    MOV AH, 0EH
    INT 10H
    JMP .loop
.backspace:
    TEST BX, BX
    JZ .loop
    DEC BX
    MOV AH, 0EH
    MOV AL, 08H
    INT 10H
    MOV AL, ' '
    INT 10H
    MOV AL, 08H
    INT 10H
    JMP .loop
.enter:
    MOV BYTE [DI+BX], 0
    MOV AH, 0EH
    MOV AL, 0DH
    INT 10H
    MOV AL, 0AH
    INT 10H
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

    MOV DI, cmd_fastfetch_str
    CALL strcmp
    JC .do_fastfetch

    MOV DI, cmd_mkdir_str
    CALL strcmp
    JC .do_mkdir

    MOV DI, cmd_touch_str
    CALL strcmp
    JC .do_touch

    MOV DI, cmd_ls_str
    CALL strcmp
    JC .do_ls

    MOV DI, cmd_cp_str
    CALL strcmp
    JC .do_cp

    MOV DI, cmd_mv_str
    CALL strcmp
    JC .do_mv

    MOV DI, cmd_cd_str
    CALL strcmp
    JC .do_cd

    MOV DI, cmd_pwd_str
    CALL strcmp
    JC .do_pwd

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
.do_fastfetch:
    CALL cmd_fastfetch
    RET
.do_mkdir:
    CALL cmd_mkdir
    RET
.do_touch:
    CALL cmd_touch
    RET
.do_ls:
    CALL cmd_ls
    RET
.do_cp:
    CALL cmd_cp
    RET
.do_mv:
    CALL cmd_mv
    RET
.do_cd:
    CALL cmd_cd
    RET
.do_pwd:
    CALL cmd_pwd
    RET


; strcmp – compare command name up to space or null
; SI = input, DI = command string
; CF=1 if match, CF=0 otherwise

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


; skip_word_and_spaces – advance SI past the current command
; word and any spaces that follow it, leaving SI at the start
; of the argument list (or at the terminating 0)

skip_word_and_spaces:
.loop:
    CMP BYTE [SI], 0
    JE .end
    CMP BYTE [SI], ' '
    JE .spaces
    INC SI
    JMP .loop
.spaces:
    CALL skip_spaces
.end:
    RET


; get_token – copy the next space/CR/null-delimited token
; SI = input cursor (advanced past the token on return)
; DI = destination buffer (null-terminated on return)

get_token:
.loop:
    MOV AL, [SI]
    CMP AL, 0
    JE .done
    CMP AL, ' '
    JE .done
    CMP AL, 0DH
    JE .done
    MOV [DI], AL
    INC SI
    INC DI
    JMP .loop
.done:
    MOV BYTE [DI], 0
    RET


; copy_str – copy a null-terminated string
; SI = source, DI = destination

copy_str:
    PUSH AX
.loop:
    MOV AL, [SI]
    MOV [DI], AL
    INC SI
    INC DI
    CMP AL, 0
    JNE .loop
    POP AX
    RET


; full_strcmp – compare two null-terminated strings in full
; SI = string A, DI = string B
; CF=1 if equal, CF=0 otherwise

full_strcmp:
    PUSH SI
    PUSH DI
    PUSH AX
.loop:
    MOV AL, [SI]
    CMP AL, [DI]
    JNE .neq
    CMP AL, 0
    JE .eq
    INC SI
    INC DI
    JMP .loop
.neq:
    CLC
    JMP .ret
.eq:
    STC
.ret:
    POP AX
    POP DI
    POP SI
    RET


; find_entry – look up a file-table entry by name
; IN:  DI = pointer to null-terminated name to search for
; OUT: CF=1 and BX = entry address if found; CF=0 otherwise

find_entry:
    PUSH CX
    PUSH DX
    MOV DX, DI          ; keep target name pointer safe in DX
    MOV BX, file_table
    MOV CX, MAX_FILES
.loop:
    CMP BYTE [BX], 0
    JE .next
    PUSH SI
    PUSH DI
    MOV SI, BX
    MOV DI, DX
    CALL full_strcmp
    POP DI
    POP SI
    JC .found
.next:
    ADD BX, ENTRY_SIZE
    LOOP .loop
    CLC
    POP DX
    POP CX
    RET
.found:
    STC
    POP DX
    POP CX
    RET


; find_free_slot – find an unused file-table entry
; OUT: CF=1 and BX = entry address if found; CF=0 if table full

find_free_slot:
    PUSH CX
    MOV BX, file_table
    MOV CX, MAX_FILES
.loop:
    CMP BYTE [BX], 0
    JE .found
    ADD BX, ENTRY_SIZE
    LOOP .loop
    CLC
    POP CX
    RET
.found:
    STC
    POP CX
    RET


; find_entry_in_cwd – like find_entry, but only considers
; entries whose parent matches [current_dir]
; IN:  DI = pointer to null-terminated name to search for
; OUT: CF=1 and BX = entry address if found; CF=0 otherwise

find_entry_in_cwd:
    PUSH CX
    PUSH DX
    PUSH AX
    MOV DX, DI
    MOV BX, file_table
    MOV CX, MAX_FILES
.loop:
    CMP BYTE [BX], 0
    JE .next
    MOV AX, [BX+18]
    CMP AX, [current_dir]
    JNE .next
    PUSH SI
    PUSH DI
    MOV SI, BX
    MOV DI, DX
    CALL full_strcmp
    POP DI
    POP SI
    JC .found
.next:
    ADD BX, ENTRY_SIZE
    LOOP .loop
    CLC
    POP AX
    POP DX
    POP CX
    RET
.found:
    STC
    POP AX
    POP DX
    POP CX
    RET


; print_cwd_path – print the current directory as ~/a/b

print_cwd_path:
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DI
    XOR CX, CX
    MOV BX, [current_dir]
.collect:
    CMP BX, ROOT_ID
    JE .collected
    MOV DI, path_stack
    MOV AX, CX
    SHL AX, 1
    ADD DI, AX
    MOV [DI], BX
    INC CX
    MOV BX, [BX+18]
    JMP .collect
.collected:
    MOV AL, '~'
    CALL print_char
    CMP CX, 0
    JE .donepath
.printloop:
    DEC CX
    MOV AL, '/'
    CALL print_char
    MOV DI, path_stack
    MOV AX, CX
    SHL AX, 1
    ADD DI, AX
    MOV BX, [DI]
    MOV SI, BX
    CALL print_string
    CMP CX, 0
    JNE .printloop
.donepath:
    POP DI
    POP CX
    POP BX
    POP AX
    RET


; print_prompt – "nabaraj@miniarch:<cwd>$ "

print_prompt:
    MOV SI, prompt_prefix
    CALL print_string
    CALL print_cwd_path
    MOV SI, prompt_suffix
    CALL print_string
    RET


; cmd_whoami

cmd_whoami:
    MOV SI, whoami_output
    CALL print_string
    RET


; cmd_datetime – reads RTC and prints date/time

cmd_datetime:
    MOV SI, date_prefix
    CALL print_string

    ; Year (2xH)
    MOV AL, 09H
    OUT 70H, AL
    IN AL, 71H
    MOV AL, '2'
    CALL print_char
    MOV AL, '0'
    CALL print_char
    CALL print_bcd

    MOV AL, '-'
    CALL print_char

    ; Month
    MOV AL, 08H
    OUT 70H, AL
    IN AL, 71H
    CALL print_bcd

    MOV AL, '-'
    CALL print_char

    ; Day
    MOV AL, 07H
    OUT 70H, AL
    IN AL, 71H
    CALL print_bcd

    MOV AL, ' '
    CALL print_char

    ; Hour
    MOV AL, 04H
    OUT 70H, AL
    IN AL, 71H
    CALL print_bcd

    MOV AL, ':'
    CALL print_char

    ; Minute
    MOV AL, 02H
    OUT 70H, AL
    IN AL, 71H
    CALL print_bcd

    MOV AL, ':'
    CALL print_char

    ; Second
    MOV AL, 00H
    OUT 70H, AL
    IN AL, 71H
    CALL print_bcd

    MOV SI, newline
    CALL print_string
    RET


; print_bcd – prints AL as two BCD digits

print_bcd:
    PUSH AX
    MOV BL, AL
    SHR AL, 4
    ADD AL, 30H
    CALL print_char
    MOV AL, BL
    AND AL, 0FH
    ADD AL, 30H
    CALL print_char
    POP AX
    RET


; atoi – SI → signed integer in AX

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
    SUB DL, 30H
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


; itoa – AX → print decimal string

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
    ADD DL, 30H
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


; cmd_fastfetch – print penguin logo + system info

cmd_fastfetch:
    MOV SI, penguin_art
    CALL print_string
    MOV SI, newline
    CALL print_string

    MOV SI, ff_os
    CALL print_string
    MOV SI, ff_host
    CALL print_string
    MOV SI, ff_kernel
    CALL print_string
    MOV SI, ff_shell
    CALL print_string
    MOV SI, ff_user
    CALL print_string
    RET


; cmd_mkdir – create a directory entry in the current directory

cmd_mkdir:
    CALL skip_word_and_spaces
    MOV DI, arg1_buf
    CALL get_token
    CMP BYTE [arg1_buf], 0
    JE .usage

    MOV DI, arg1_buf
    CALL find_entry_in_cwd
    JC .exists

    CALL find_free_slot
    JNC .full

    MOV SI, arg1_buf
    MOV DI, BX
    CALL copy_str
    MOV BYTE [BX+13], 1     ; is_dir = 1
    MOV WORD [BX+14], 0     ; size = 0
    MOV WORD [BX+16], 0     ; data_offset = 0
    MOV AX, [current_dir]
    MOV [BX+18], AX         ; parent = current_dir
    RET
.usage:
    MOV SI, mkdir_usage_msg
    CALL print_string
    RET
.exists:
    MOV SI, exists_msg
    CALL print_string
    RET
.full:
    MOV SI, full_msg
    CALL print_string
    RET


; cmd_touch – create an empty file entry (no-op if it exists)

cmd_touch:
    CALL skip_word_and_spaces
    MOV DI, arg1_buf
    CALL get_token
    CMP BYTE [arg1_buf], 0
    JE .usage

    MOV DI, arg1_buf
    CALL find_entry_in_cwd
    JC .done                ; already exists, nothing to do

    CALL find_free_slot
    JNC .full

    MOV SI, arg1_buf
    MOV DI, BX
    CALL copy_str
    MOV BYTE [BX+13], 0     ; is_dir = 0
    MOV WORD [BX+14], 0     ; size = 0
    MOV WORD [BX+16], 0     ; data_offset = 0
    MOV AX, [current_dir]
    MOV [BX+18], AX         ; parent = current_dir
.done:
    RET
.usage:
    MOV SI, touch_usage_msg
    CALL print_string
    RET
.full:
    MOV SI, full_msg
    CALL print_string
    RET


; cmd_ls – list entries that live in the current directory

cmd_ls:
    MOV BX, file_table
    MOV CX, MAX_FILES
.loop:
    CMP BYTE [BX], 0
    JE .skip
    MOV AX, [BX+18]
    CMP AX, [current_dir]
    JNE .skip
    MOV SI, BX
    CALL print_string
    CMP BYTE [BX+13], 1
    JNE .noslash
    MOV AL, '/'
    CALL print_char
.noslash:
    MOV AL, ' '
    CALL print_char
.skip:
    ADD BX, ENTRY_SIZE
    LOOP .loop
    MOV SI, newline
    CALL print_string
    RET


; cmd_cp – copy a file entry (and its data), within the cwd

cmd_cp:
    CALL skip_word_and_spaces
    MOV DI, arg1_buf
    CALL get_token
    CALL skip_spaces
    MOV DI, arg2_buf
    CALL get_token

    CMP BYTE [arg1_buf], 0
    JE .usage
    CMP BYTE [arg2_buf], 0
    JE .usage

    MOV DI, arg1_buf
    CALL find_entry_in_cwd
    JNC .nosrc
    MOV [src_ptr], BX

    MOV DI, arg2_buf
    CALL find_entry_in_cwd
    JC .havedst
    CALL find_free_slot
    JNC .full
.havedst:
    MOV [dst_ptr], BX

    MOV SI, arg2_buf
    MOV DI, [dst_ptr]
    CALL copy_str

    MOV BX, [src_ptr]
    MOV AL, [BX+13]
    MOV DI, [dst_ptr]
    MOV [DI+13], AL         ; copy is_dir flag

    MOV BX, [src_ptr]
    MOV AX, [BX+14]         ; AX = src size
    MOV DI, [dst_ptr]
    MOV [DI+14], AX         ; dst size = src size

    MOV AX, [current_dir]
    MOV DI, [dst_ptr]
    MOV [DI+18], AX         ; dst parent = current_dir

    MOV DX, [data_used]
    MOV DI, [dst_ptr]
    MOV [DI+16], DX         ; dst data_offset = current free offset

    MOV BX, [src_ptr]
    MOV AX, [BX+14]
    CMP AX, 0
    JE .nocopy

    MOV BX, [src_ptr]
    MOV SI, [BX+16]
    ADD SI, file_data_area  ; SI = absolute src data pointer
    MOV DI, DX
    ADD DI, file_data_area  ; DI = absolute dst data pointer
    MOV CX, AX
    CLD
    REP MOVSB
.nocopy:
    ADD [data_used], AX
    RET
.usage:
    MOV SI, cp_usage_msg
    CALL print_string
    RET
.nosrc:
    MOV SI, nofile_msg
    CALL print_string
    RET
.full:
    MOV SI, full_msg
    CALL print_string
    RET


; cmd_mv – rename a file-table entry within the cwd

cmd_mv:
    CALL skip_word_and_spaces
    MOV DI, arg1_buf
    CALL get_token
    CALL skip_spaces
    MOV DI, arg2_buf
    CALL get_token

    CMP BYTE [arg1_buf], 0
    JE .usage
    CMP BYTE [arg2_buf], 0
    JE .usage

    MOV DI, arg1_buf
    CALL find_entry_in_cwd
    JNC .nosrc

    MOV SI, arg2_buf
    MOV DI, BX
    CALL copy_str
    RET
.usage:
    MOV SI, mv_usage_msg
    CALL print_string
    RET
.nosrc:
    MOV SI, nofile_msg
    CALL print_string
    RET


; cmd_cd – change current directory (supports NAME, .., ~)

cmd_cd:
    CALL skip_word_and_spaces
    MOV DI, arg1_buf
    CALL get_token
    CMP BYTE [arg1_buf], 0
    JE .tohome

    MOV AL, [arg1_buf]
    CMP AL, '~'
    JNE .checkdotdot
    CMP BYTE [arg1_buf+1], 0
    JNE .checkdotdot
    JMP .tohome

.checkdotdot:
    CMP AL, '.'
    JNE .lookup
    CMP BYTE [arg1_buf+1], '.'
    JNE .lookup
    CMP BYTE [arg1_buf+2], 0
    JNE .lookup

    MOV BX, [current_dir]
    CMP BX, ROOT_ID
    JE .ret
    MOV AX, [BX+18]
    MOV [current_dir], AX
    RET

.lookup:
    MOV DI, arg1_buf
    CALL find_entry_in_cwd
    JNC .notfound
    CMP BYTE [BX+13], 1
    JNE .notdir
    MOV [current_dir], BX
    RET
.tohome:
    MOV WORD [current_dir], ROOT_ID
.ret:
    RET
.notfound:
    MOV SI, nofile_msg
    CALL print_string
    RET
.notdir:
    MOV SI, notdir_msg
    CALL print_string
    RET


; cmd_pwd – print the current directory path

cmd_pwd:
    CALL print_cwd_path
    MOV SI, newline
    CALL print_string
    RET


; Data

welcome_msg    db 'Simple Shell v1.0', 0DH, 0AH, 0
unknown_msg    db 'Unknown command', 0DH, 0AH, 0
whoami_output  db 'nabaraj', 0DH, 0AH, 0
date_prefix    db 'Date: ', 0
newline        db 0DH, 0AH, 0
calc_error_msg db 'Invalid calc usage or division by zero', 0DH, 0AH, 0

cmd_datetime_str db 'datetime', 0
cmd_whoami_str   db 'whoami', 0
cmd_calc_str     db 'calc', 0
cmd_fastfetch_str db 'fastfetch', 0
cmd_mkdir_str    db 'mkdir', 0
cmd_touch_str    db 'touch', 0
cmd_ls_str       db 'ls', 0
cmd_cp_str       db 'cp', 0
cmd_mv_str       db 'mv', 0
cmd_cd_str       db 'cd', 0
cmd_pwd_str      db 'pwd', 0

mkdir_usage_msg db 'usage: mkdir <name>', 0DH, 0AH, 0
touch_usage_msg db 'usage: touch <name>', 0DH, 0AH, 0
cp_usage_msg    db 'usage: cp <src> <dst>', 0DH, 0AH, 0
mv_usage_msg    db 'usage: mv <src> <dst>', 0DH, 0AH, 0
exists_msg      db 'mkdir: already exists', 0DH, 0AH, 0
nofile_msg      db 'no such file or directory', 0DH, 0AH, 0
notdir_msg      db 'not a directory', 0DH, 0AH, 0
full_msg        db 'file table full', 0DH, 0AH, 0

prompt_prefix db 'nabaraj@miniarch:', 0
prompt_suffix db '$ ', 0


; In-memory file table, rooted at home (~)
; entry layout (20 bytes): name(13) db, is_dir(1) db,
;                          size(2) dw, data_offset(2) dw,
;                          parent(2) dw
; parent/current_dir == ROOT_ID means "home" (~), which is a
; virtual node and has no entry of its own.

MAX_FILES  EQU 16
ENTRY_SIZE EQU 20
ROOT_ID    EQU 0FFFFH

arg1_buf TIMES 16 DB 0
arg2_buf TIMES 16 DB 0
src_ptr  DW 0
dst_ptr  DW 0
data_used DW 0
current_dir DW ROOT_ID
path_stack TIMES 8 DW 0

file_table TIMES (MAX_FILES * ENTRY_SIZE) DB 0
file_data_area TIMES 512 DB 0

penguin_art db '    .--.    ', 0DH, 0AH
            db '   |o_o |   ', 0DH, 0AH
            db '   |:_/ |   ', 0DH, 0AH
            db '  //   \ \  ', 0DH, 0AH
            db ' (|     | ) ', 0DH, 0AH
            db ' /  \_   _/ ', 0DH, 0AH
            db ' \___)=(___/', 0DH, 0AH, 0

ff_os      db 'OS: Simple Shell x86 (real mode)', 0DH, 0AH, 0
ff_host    db 'Host: miniarch', 0DH, 0AH, 0
ff_kernel  db 'Kernel: BIOS 16-bit', 0DH, 0AH, 0
ff_shell   db 'Shell: shell.asm v1.0', 0DH, 0AH, 0
ff_user    db 'User: nabaraj', 0DH, 0AH, 0

input_buf TIMES 64 DB 0

; Pad shell to exactly 4096 bytes (8 sectors) to match kernel's read size
TIMES 4096 - ($ - $$) DB 0