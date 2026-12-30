if exists('b:current_syntax') | finish | endif
syntax match snippetsComment /^#.*/
syntax match snippetsHead /^snippet\s\+\S\+.*/ contains=snippetsWord
syntax match snippetsWord /\(^snippet\s\+\)\@<=\S\+/ contained
syntax match snippetsGap /\\\@<!\$\d\+\|\\\@<!\${\d\+[^}]*}/
highlight default link snippetsComment Comment
highlight default link snippetsHead Statement
highlight default link snippetsWord Function
highlight default link snippetsGap Number
let b:current_syntax = 'snippets'
