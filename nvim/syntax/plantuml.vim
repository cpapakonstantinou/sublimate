" PlantUML highlighting, kept small so it needs no extra plugin.
if exists('b:current_syntax') | finish | endif
syntax case ignore
syntax match plantumlTag /^\s*@\(start\|end\)\w\+/
syntax match plantumlPre /^\s*!\w\+/
syntax keyword plantumlType actor participant usecase class interface enum abstract annotation component database entity
      \ boundary control collections queue node cloud folder frame package namespace rectangle card artifact storage state object map file agent person stack
syntax keyword plantumlKeyword as is extends implements title header footer legend caption note end left right top bottom of over on link
      \ if then else elseif endif while endwhile repeat fork again endfork split start stop kill detach partition swimlane backward
      \ alt opt loop par break critical group ref activate deactivate destroy create return autonumber newpage together
      \ skinparam hide show scale direction order skin allow_mixing autoactivate
syntax match plantumlArrow /[<|*ox#+^}]\?[-.=]\+\(\[[^]]*\]\)\?\([lrud]\w*\)\?[-.=]*[|>*ox#+^{\\\/]\+/
syntax match plantumlColor /#\x\{3,8}\>\|#\a\+\>/
syntax match plantumlStereo /<<.\{-}>>/
syntax region plantumlString start=/"/ end=/"/ oneline
syntax match plantumlActivity /^\s*:.*[;|<>\/\]}]$/
syntax match plantumlComment /^\s*'.*$/
syntax region plantumlComment start=/\/'/ end=/'\//
highlight default link plantumlTag PreProc
highlight default link plantumlPre PreProc
highlight default link plantumlType Type
highlight default link plantumlKeyword Statement
highlight default link plantumlArrow Operator
highlight default link plantumlColor Number
highlight default link plantumlStereo Special
highlight default link plantumlString String
highlight default link plantumlActivity String
highlight default link plantumlComment Comment
let b:current_syntax = 'plantuml'
