if exists("b:current_syntax")
  finish
endif

syntax clear

syntax match ilComment "//.*$"
syntax match ilLabel /^\s*IL_[0-9A-Fa-f]\+:/
syntax match ilDirective /^\s*\.[A-Za-z0-9_.]*/
syntax match ilOpcode /^\s*IL_[0-9A-Fa-f]\+:\s*\zs[a-z][a-z0-9_.]*/
syntax match ilNumber /\<0x[0-9A-Fa-f]\+\>\|\<-\?\d\+\>/
syntax match ilString /"[^"]*"/
syntax match ilAssemblyRef /\[[^\]]*\]/

syntax keyword ilKeyword public private protected internal static virtual override abstract sealed class interface struct enum method field property event extends implements cil managed beforefieldinit auto ansi value valuetype void bool char string object
syntax keyword ilKeyword int8 int16 int32 int64 uint8 uint16 uint32 uint64 float32 float64 native

highlight def link ilComment Comment
highlight def link ilLabel Label
highlight def link ilDirective PreProc
highlight def link ilOpcode Function
highlight def link ilNumber Number
highlight def link ilString String
highlight def link ilAssemblyRef Type
highlight def link ilKeyword Keyword

let b:current_syntax = "il"
