-module(lexer).
-moduledoc """
Lexer for AVR assembly source code.

A lexer breaks up the source code into small units called tokens. The lexer
supports identifiers, integer literals, and the comma operator. Whitespace is
ignored except for newlines.

## Example:

```
1> lexer:lex(~"mov r16, 0\nnop").
[{ident, ~"mov"}, {ident, ~"r16"}, comma, {int, ~"0"}, newline, {ident, ~"nop"}]
```
""".

-export([lex/1]).

-define(IS_LETTER(C), (C >= $a andalso C =< $z orelse C >= $A andalso C =< $Z)).

-define(IS_DIGIT(C), (C >= $0 andalso C =< $9)).

-define(IS_WHITESPACE(C), (C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r)).

-doc """
Turns a binary into a list of tokens.
""".
lex(Input) -> lex(Input, []).

lex(<<>>, Tokens) ->
    lists:reverse(Tokens);
lex(Input, Tokens) ->
    {Token, Rest} = tokenize(Input),
    lex(Rest, [Token | Tokens]).

tokenize(<<C, Rest/binary>>) when ?IS_LETTER(C) ->
    read_ident(Rest, <<C>>);
tokenize(<<C, Rest/binary>>) when ?IS_DIGIT(C) ->
    read_int(Rest, <<C>>);
tokenize(<<$,, Rest/binary>>) ->
    {comma, Rest};
tokenize(<<$\n, Rest/binary>>) ->
    {newline, Rest};
tokenize(<<C, Rest/binary>>) when ?IS_WHITESPACE(C) ->
    tokenize(Rest);
tokenize(<<C, Rest/binary>>) ->
    {{illegal, <<C>>}, Rest}.

-doc """
Returns leading letters as an identifier or keyword token, plus the remaining input. 

### Example:

```
2> lexer:read_ident(~"foo")
{{ident, ~"foo"}, ~""}
```
""".
read_ident(<<C, Rest/binary>>, Acc) when ?IS_LETTER(C); ?IS_DIGIT(C) ->
    read_ident(Rest, <<Acc/binary, C>>);
read_ident(Rest, Acc) ->
    {tokenize_word(Acc), Rest}.

-doc """
Returns leading decimal digits as an integer token, plus the remaining input.

### Example:

```
1> lexer:read_uint(~"123abc").
{{int, ~"123"}, ~"abc"}
```
""".
read_int(<<C, Rest/binary>>, Acc) when ?IS_DIGIT(C) ->
    read_int(Rest, <<Acc/binary, C>>);
read_int(Rest, Acc) ->
    {{int, Acc}, Rest}.

-doc """
Maps a word to a keyword, or else treats it as an identifier.
""".
tokenize_word(Ident) -> {ident, Ident}.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

lex_test() ->
    ?assertEqual([{int, ~"1"}, comma, {ident, ~"foo"}], lex(~"1, foo")),
    ?assertEqual([{illegal, ~"~"}], lex(~"~")),
    ?assertEqual(
        [{ident, ~"mov"}, {ident, ~"r16"}, comma, {int, ~"0"}, newline, {ident, ~"nop"}],
        lex(~"mov r16, 0\nnop")
    ).

read_ident_test() ->
    ?assertEqual({{ident, ~"foo"}, ~""}, read_ident(~"foo", <<>>)).

read_int_test() ->
    ?assertEqual({{int, ~"123"}, ~"abc"}, read_int(~"123abc", <<>>)).

tokenize_word_test() ->
    ?assertEqual({ident, ~"foo123"}, tokenize_word(~"foo123")).

-endif.
