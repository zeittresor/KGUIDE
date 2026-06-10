; KGUIDE.ASM - ultra compact AmigaGuide / Markdown text viewer for KolibriOS
; Build: fasm KGUIDE.ASM KGUIDE
; Target: KolibriOS / Menuet binary, FASM, no external libraries
;
; Notes:
; - Reads an ASCII text file into a fixed 64 KiB buffer using KolibriOS syscall 70.
; - Accepts .guide, .md and plain text. It does lightweight display-normalization only.
; - Default file: /rd/1/README.GUIDE
; - You can launch with a file path parameter, e.g. KGUIDE /hd0/1/docs/manual.md
; - Mouse GUI: click path field, type path, click Load. Guide/MD buttons load samples.

use32
org 0

; -----------------------------------------------------------------------------
; KolibriOS executable header
; -----------------------------------------------------------------------------
db 'MENUET01'
dd 1
dd START
dd I_END
dd MEM
dd STACKTOP
dd PARAMS
dd 0

; -----------------------------------------------------------------------------
; Constants
; -----------------------------------------------------------------------------
WIN_X           = 50
WIN_Y           = 50
WIN_W           = 640
WIN_H           = 450
TEXT_X          = 10
TEXT_Y          = 72
LINE_H          = 10
VISIBLE_LINES   = 34
MAX_LINES       = 4096
FILEBUF_SIZE    = 65536

BTN_UP          = 2
BTN_DOWN        = 3
BTN_PGUP        = 4
BTN_PGDN        = 5
BTN_HOME        = 6
BTN_END         = 7
BTN_PATH        = 8
BTN_LOAD        = 9
BTN_GUIDE       = 10
BTN_MD          = 11
BTN_CLOSE       = 12

; -----------------------------------------------------------------------------
; Program start
; -----------------------------------------------------------------------------
START:
        mov     dword [edit_mode],0
        call    copy_default_filename
        call    parse_params
        call    load_file
        call    build_lines

redraw:
        call    draw_window

wait_event:
        mov     eax,10                  ; wait event
        int     0x40
        cmp     eax,1                   ; redraw
        je      redraw
        cmp     eax,2                   ; key
        je      key_event
        cmp     eax,3                   ; button
        je      button_event
        jmp     wait_event

exit_app:
        mov     eax,-1
        int     0x40

; -----------------------------------------------------------------------------
; Keyboard: normal viewer keys, plus path edit when the file field is active.
; q/Esc close, k/up, j/down, b/page up, space/page down, g/home, G/end
; -----------------------------------------------------------------------------
key_event:
        mov     eax,2
        int     0x40
        cmp     dword [edit_mode],1
        je      edit_key_event
        cmp     ah,27
        je      exit_app
        cmp     ah,'q'
        je      exit_app
        cmp     ah,'k'
        je      scroll_up_redraw
        cmp     ah,'j'
        je      scroll_down_redraw
        cmp     ah,'b'
        je      page_up_redraw
        cmp     ah,' '
        je      page_down_redraw
        cmp     ah,'g'
        je      home_redraw
        cmp     ah,'G'
        je      end_redraw
        jmp     wait_event

edit_key_event:
        cmp     ah,27
        je      edit_off_redraw
        cmp     ah,13
        je      load_current_redraw
        cmp     ah,8
        je      edit_backspace_redraw
        cmp     ah,32
        jb      redraw
        cmp     ah,126
        ja      redraw
        mov     al,ah
        call    append_filename_char
        jmp     redraw

edit_backspace_redraw:
        call    backspace_filename
        jmp     redraw

edit_off_redraw:
        mov     dword [edit_mode],0
        jmp     redraw

; -----------------------------------------------------------------------------
; Buttons
; -----------------------------------------------------------------------------
button_event:
        mov     eax,17
        int     0x40
        cmp     ah,1                    ; standard close button
        je      exit_app
        cmp     ah,BTN_CLOSE
        je      exit_app
        cmp     ah,BTN_PATH
        je      path_edit_redraw
        cmp     ah,BTN_LOAD
        je      load_current_redraw
        cmp     ah,BTN_GUIDE
        je      load_guide_redraw
        cmp     ah,BTN_MD
        je      load_md_redraw
        cmp     ah,BTN_UP
        je      scroll_up_redraw
        cmp     ah,BTN_DOWN
        je      scroll_down_redraw
        cmp     ah,BTN_PGUP
        je      page_up_redraw
        cmp     ah,BTN_PGDN
        je      page_down_redraw
        cmp     ah,BTN_HOME
        je      home_redraw
        cmp     ah,BTN_END
        je      end_redraw
        jmp     wait_event

scroll_up_redraw:
        cmp     dword [line_offset],0
        jz      redraw
        dec     dword [line_offset]
        jmp     redraw

scroll_down_redraw:
        mov     eax,[line_offset]
        inc     eax
        cmp     eax,[line_count]
        jae     redraw
        mov     [line_offset],eax
        jmp     redraw

page_up_redraw:
        mov     eax,[line_offset]
        cmp     eax,VISIBLE_LINES
        jb      .zero
        sub     eax,VISIBLE_LINES
        mov     [line_offset],eax
        jmp     redraw
.zero:
        mov     dword [line_offset],0
        jmp     redraw

page_down_redraw:
        mov     eax,[line_offset]
        add     eax,VISIBLE_LINES
        cmp     eax,[line_count]
        jb      .store
        mov     eax,[line_count]
        test    eax,eax
        jz      .store
        dec     eax
.store:
        mov     [line_offset],eax
        jmp     redraw

home_redraw:
        mov     dword [line_offset],0
        jmp     redraw

end_redraw:
        mov     eax,[line_count]
        cmp     eax,VISIBLE_LINES
        jbe     .zero
        sub     eax,VISIBLE_LINES
        mov     [line_offset],eax
        jmp     redraw
.zero:
        mov     dword [line_offset],0
        jmp     redraw

path_edit_redraw:
        mov     dword [edit_mode],1
        jmp     redraw

load_current_redraw:
        mov     dword [edit_mode],0
        call    load_file
        call    build_lines
        jmp     redraw

load_guide_redraw:
        mov     dword [edit_mode],0
        call    copy_default_filename
        call    load_file
        call    build_lines
        jmp     redraw

load_md_redraw:
        mov     dword [edit_mode],0
        call    copy_sample_md_filename
        call    load_file
        call    build_lines
        jmp     redraw

; -----------------------------------------------------------------------------
; Draw GUI
; -----------------------------------------------------------------------------
draw_window:
        mov     eax,12                  ; begin redraw
        mov     ebx,1
        int     0x40

        mov     eax,0                   ; define/draw window
        mov     ebx,(WIN_X shl 16)+WIN_W
        mov     ecx,(WIN_Y shl 16)+WIN_H
        mov     edx,0x33FFFFFF
        xor     esi,esi
        mov     edi,app_title
        int     0x40

        ; toolbar text
        mov     eax,4
        mov     ebx,(10 shl 16)+8
        mov     ecx,0x90000000
        mov     edx,toolbar_text
        int     0x40

        ; buttons first, then text overlays for the clickable file field
        call    draw_buttons

        ; file label
        mov     eax,4
        mov     ebx,(10 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,txt_file
        int     0x40

        ; filename/status
        mov     eax,4
        mov     ebx,(52 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,filename
        int     0x40

        ; edit marker
        cmp     dword [edit_mode],1
        jne     .no_edit
        mov     eax,4
        mov     ebx,(315 shl 16)+29
        mov     ecx,0x90000000
        mov     edx,txt_edit
        int     0x40
.no_edit:

        call    draw_document_lines

        ; footer
        mov     eax,4
        mov     ebx,(10 shl 16)+426
        mov     ecx,0x80000000
        mov     edx,footer_text
        int     0x40

        mov     eax,12                  ; end redraw
        mov     ebx,2
        int     0x40
        ret

draw_buttons:
        ; clickable filename field
        mov     eax,8
        mov     ebx,(48 shl 16)+328
        mov     ecx,(24 shl 16)+18
        mov     edx,BTN_PATH
        mov     esi,0x00FFFFFF
        int     0x40

        ; Load current path
        mov     eax,8
        mov     ebx,(382 shl 16)+46
        mov     ecx,(24 shl 16)+18
        mov     edx,BTN_LOAD
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(390 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,txt_load
        int     0x40

        ; Default Guide sample
        mov     eax,8
        mov     ebx,(433 shl 16)+48
        mov     ecx,(24 shl 16)+18
        mov     edx,BTN_GUIDE
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(438 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,txt_guide
        int     0x40

        ; Markdown sample
        mov     eax,8
        mov     ebx,(486 shl 16)+34
        mov     ecx,(24 shl 16)+18
        mov     edx,BTN_MD
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(493 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,txt_md
        int     0x40

        ; Close
        mov     eax,8
        mov     ebx,(525 shl 16)+52
        mov     ecx,(24 shl 16)+18
        mov     edx,BTN_CLOSE
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(532 shl 16)+29
        mov     ecx,0x80000000
        mov     edx,txt_close
        int     0x40

        ; Up
        mov     eax,8
        mov     ebx,(10 shl 16)+40
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_UP
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(24 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_up
        int     0x40

        ; Down
        mov     eax,8
        mov     ebx,(55 shl 16)+40
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_DOWN
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(65 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_down
        int     0x40

        ; PgUp
        mov     eax,8
        mov     ebx,(100 shl 16)+48
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_PGUP
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(109 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_pgup
        int     0x40

        ; PgDn
        mov     eax,8
        mov     ebx,(153 shl 16)+48
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_PGDN
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(162 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_pgdn
        int     0x40

        ; Home
        mov     eax,8
        mov     ebx,(206 shl 16)+48
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_HOME
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(213 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_home
        int     0x40

        ; End
        mov     eax,8
        mov     ebx,(259 shl 16)+48
        mov     ecx,(48 shl 16)+18
        mov     edx,BTN_END
        mov     esi,0x00D0D0D0
        int     0x40
        mov     eax,4
        mov     ebx,(271 shl 16)+53
        mov     ecx,0x80000000
        mov     edx,txt_end
        int     0x40
        ret

draw_document_lines:
        mov     edi,[line_offset]       ; current source line index
        xor     ecx,ecx                 ; visible line counter
        mov     dword [draw_y],TEXT_Y
.next:
        cmp     ecx,VISIBLE_LINES
        jae     .done
        cmp     edi,[line_count]
        jae     .done

        mov     edx,[line_ptrs+edi*4]
        call    visible_line_ptr        ; edx adjusted for guide/md prefix

        push    ecx
        push    edi
        mov     eax,4
        mov     ebx,(TEXT_X shl 16)
        add     ebx,[draw_y]
        mov     ecx,0x90000000
        int     0x40
        pop     edi
        pop     ecx

        add     dword [draw_y],LINE_H
        inc     edi
        inc     ecx
        jmp     .next
.done:
        ret

; Input: edx = raw line pointer. Output: edx = display pointer.
; Very small normalizer: removes common AmigaGuide/Markdown line prefixes.
visible_line_ptr:
.skip_spaces:
        cmp     byte [edx],' '
        jne     .check
        inc     edx
        jmp     .skip_spaces
.check:
        cmp     byte [edx],'@'          ; AmigaGuide command: @NODE, @DATABASE, ...
        je      .skip_word
        cmp     byte [edx],'#'          ; Markdown heading
        je      .skip_hash
        cmp     byte [edx],'>'          ; Markdown quote
        je      .one_then_spaces
        cmp     byte [edx],'-'          ; Markdown list
        je      .one_then_spaces
        cmp     byte [edx],'*'          ; Markdown list/bold at line start
        je      .stars
        ret
.skip_hash:
        cmp     byte [edx],'#'
        jne     .spaces_after
        inc     edx
        jmp     .skip_hash
.stars:
        cmp     byte [edx],'*'
        jne     .spaces_after
        inc     edx
        jmp     .stars
.one_then_spaces:
        inc     edx
        jmp     .spaces_after
.skip_word:
        inc     edx                     ; skip @
.word_loop:
        cmp     byte [edx],0
        je      .blank_line
        cmp     byte [edx],' '
        je      .spaces_after
        inc     edx
        jmp     .word_loop
.spaces_after:
        cmp     byte [edx],' '
        jne     .ret2
        inc     edx
        jmp     .spaces_after
.ret2:
        ret
.blank_line:
        mov     edx,blank
        ret

; -----------------------------------------------------------------------------
; File handling
; -----------------------------------------------------------------------------
copy_default_filename:
        mov     esi,default_file
        mov     edi,filename
        call    strcpy
        ret

copy_sample_md_filename:
        mov     esi,sample_md_file
        mov     edi,filename
        call    strcpy
        ret

parse_params:
        mov     esi,PARAMS
.skip:
        cmp     byte [esi],' '
        jne     .check
        inc     esi
        jmp     .skip
.check:
        cmp     byte [esi],0
        je      .done
        mov     edi,filename
        cmp     byte [esi],'"'
        jne     .copy_plain
        inc     esi
.copy_quote:
        lodsb
        cmp     al,0
        je      .term
        cmp     al,'"'
        je      .term
        stosb
        jmp     .copy_quote
.copy_plain:
        lodsb
        cmp     al,0
        je      .term
        cmp     al,' '
        je      .term
        stosb
        jmp     .copy_plain
.term:
        mov     byte [edi],0
.done:
        ret

load_file:
        mov     dword [file_size],0
        mov     dword [read_block+12],FILEBUF_SIZE-1
        mov     dword [read_block+16],file_buffer
        mov     dword [read_block+21],filename
        mov     eax,70
        mov     ebx,read_block
        int     0x40
        test    eax,eax
        jnz     .fallback
        mov     [file_size],ebx         ; KolibriOS convention: bytes read in ebx
        cmp     ebx,FILEBUF_SIZE-1
        jb      .zero
        mov     ebx,FILEBUF_SIZE-1
.zero:
        mov     byte [file_buffer+ebx],0
        ret
.fallback:
        call    copy_builtin_doc
        ret

copy_builtin_doc:
        mov     esi,builtin_doc
        mov     edi,file_buffer
        xor     ecx,ecx
.copy:
        lodsb
        stosb
        inc     ecx
        test    al,al
        jnz     .copy
        dec     ecx
        mov     [file_size],ecx
        ret

strcpy:
        lodsb
        stosb
        test    al,al
        jnz     strcpy
        ret

append_filename_char:
        mov     dl,al
        mov     edi,filename
        mov     ecx,259
.find:
        cmp     byte [edi],0
        je      .store
        inc     edi
        loop    .find
        ret
.store:
        mov     [edi],dl
        inc     edi
        mov     byte [edi],0
        ret

backspace_filename:
        mov     edi,filename
        cmp     byte [edi],0
        je      .ret
.find_end:
        cmp     byte [edi],0
        je      .zap
        inc     edi
        jmp     .find_end
.zap:
        dec     edi
        mov     byte [edi],0
.ret:
        ret

; -----------------------------------------------------------------------------
; Convert loaded buffer into NUL-terminated lines and pointer table.
; -----------------------------------------------------------------------------
build_lines:
        mov     dword [line_count],0
        mov     dword [line_offset],0
        mov     esi,file_buffer
        mov     ecx,[file_size]
        test    ecx,ecx
        jz      .done
        call    add_line
.loop:
        test    ecx,ecx
        jz      .done
        lodsb
        dec     ecx
        cmp     al,13                   ; CR
        je      .newline
        cmp     al,10                   ; LF
        je      .newline
        cmp     al,9                    ; tab -> space
        jne     .loop
        mov     byte [esi-1],' '
        jmp     .loop
.newline:
        mov     byte [esi-1],0
.skip_more:
        test    ecx,ecx
        jz      .loop
        mov     al,[esi]
        cmp     al,13
        je      .zero_skip
        cmp     al,10
        je      .zero_skip
        call    add_line
        jmp     .loop
.zero_skip:
        mov     byte [esi],0
        inc     esi
        dec     ecx
        jmp     .skip_more
.done:
        ret

add_line:
        mov     eax,[line_count]
        cmp     eax,MAX_LINES
        jae     .ret
        mov     [line_ptrs+eax*4],esi
        inc     dword [line_count]
.ret:
        ret

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
app_title       db 'KGUIDE - KolibriOS Guide/MD Viewer',0
toolbar_text    db 'Mouse GUI: click file field, type path, Load. Guide/MD buttons load samples.',0
footer_text     db 'Mouse: Load, Guide, MD, Up, Dn, PgU, PgD, Hom, End, Close',0
txt_file        db 'File:',0
txt_edit        db '<edit>',0
txt_load        db 'Load',0
txt_guide       db 'Guide',0
txt_md          db 'MD',0
txt_close       db 'Close',0
txt_up          db 'Up',0
txt_down        db 'Dn',0
txt_pgup        db 'PgU',0
txt_pgdn        db 'PgD',0
txt_home        db 'Hom',0
txt_end         db 'End',0
blank           db 0

default_file    db '/rd/1/README.GUIDE',0
sample_md_file  db '/rd/1/SAMPLE.md',0

builtin_doc:
        db '# KGUIDE',13,10
        db 13,10
        db 'Could not load the requested file.',13,10
        db 13,10
        db 'Put README.GUIDE into /rd/1/ or launch:',13,10
        db 'Click File field, type path, press Enter or click Load.',13,10
        db 13,10
        db 'Supported text input:',13,10
        db '- AmigaGuide-style .guide files, lightly normalized',13,10
        db '- Markdown .md files, lightly normalized',13,10
        db '- Plain ASCII text',13,10
        db 13,10
        db 'Mouse buttons are available for loading and navigation.',13,10
        db 0

; Function 70 block for read file:
; dd subfunction, dq offset, dd bytes, dd buffer, db name_encoding, dd path_ptr
read_block:
        dd 0
        dd 0,0
        dd FILEBUF_SIZE-1
        dd file_buffer
        db 0
        dd filename

; -----------------------------------------------------------------------------
; Uninitialized data / stack
; -----------------------------------------------------------------------------
I_END:
align 4
PARAMS          rb 256
filename        rb 260
file_size       dd ?
line_count      dd ?
line_offset     dd ?
draw_y          dd ?
edit_mode       dd ?
line_ptrs       rd MAX_LINES
file_buffer     rb FILEBUF_SIZE
align 16
                rb 8192
STACKTOP:
MEM:
