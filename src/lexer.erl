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

-include("lexer.hrl").

-define(IS_LETTER(C), (C >= $a andalso C =< $z orelse C >= $A andalso C =< $Z)).

-define(IS_DIGIT(C), (C >= $0 andalso C =< $9)).

-define(IS_WHITESPACE(C), (C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r)).

-doc """
Turns a binary into a list of tokens.
""".
-spec lex(binary()) -> [token()].
lex(Input) -> lex(Input, [], 1).

-spec lex(binary(), [token()], pos_integer()) -> [token()].
lex(<<>>, Tokens, _Line) ->
    lists:reverse(Tokens);
lex(Input, Tokens, Line) ->
    {Token, Rest} = tokenize(Input, Line),
    lex(Rest, [Token | Tokens], Line).

-spec tokenize(binary(), pos_integer()) -> {token(), Rest} when Rest :: binary().
tokenize(<<C, Rest/binary>>, Line) when ?IS_LETTER(C) ->
    read_ident(Rest, <<C>>, Line);
tokenize(<<C, Rest/binary>>, Line) when ?IS_DIGIT(C) ->
    read_int(Rest, <<C>>, Line);
tokenize(<<$,, Rest/binary>>, Line) ->
    {#token{kind = comma, line = Line}, Rest};
tokenize(<<$\n, Rest/binary>>, Line) ->
    {#token{kind = newline, line = Line}, Rest};
tokenize(<<C, Rest/binary>>, Line) when ?IS_WHITESPACE(C) ->
    tokenize(Rest, Line);
tokenize(<<C, Rest/binary>>, Line) ->
    {#token{kind = illegal, lexeme = <<C>>, line = Line}, Rest}.

-doc """
Returns leading letters as an identifier or keyword token, plus the remaining input. 

### Example:

```
2> lexer:read_ident(~"foo")
{{ident, ~"foo"}, ~""}
```
""".
-spec read_ident(binary(), binary(), pos_integer()) -> {token(), Rest} when Rest :: binary().
read_ident(<<C, Rest/binary>>, Acc, Line) when ?IS_LETTER(C); ?IS_DIGIT(C) ->
    read_ident(Rest, <<Acc/binary, C>>, Line);
read_ident(Rest, Acc, Line) ->
    {tokenize_word(Acc, Line), Rest}.

-doc """
Returns leading decimal digits as an integer token, plus the remaining input.

### Example:

```
1> lexer:read_uint(~"123abc").
{{int, ~"123"}, ~"abc"}
```
""".
-spec read_int(binary(), binary(), pos_integer()) -> {token(), Rest} when Rest :: binary().
read_int(<<C, Rest/binary>>, Acc, Line) when ?IS_DIGIT(C) ->
    read_int(Rest, <<Acc/binary, C>>, Line);
read_int(Rest, Acc, Line) ->
    Token = #token{kind = int, lexeme = Acc, line = Line},
    {Token, Rest}.

-doc """
Maps a word to a keyword, or else treats it as an identifier.
""".
-spec tokenize_word(binary(), pos_integer()) -> token().
tokenize_word(Ident, Line) -> #token{kind = ident, lexeme = Ident, line = Line}.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

lex_test() ->
    ?assertMatch(
        [
            #token{kind = int, lexeme = ~"1"},
            #token{kind = comma},
            #token{kind = ident, lexeme = ~"foo"}
        ],
        lex(~"1, foo")
    ),
    ?assertMatch([#token{kind = illegal, lexeme = ~"~"}], lex(~"~")),
    ?assertMatch(
        [
            #token{kind = ident, lexeme = ~"mov"},
            #token{kind = ident, lexeme = ~"r16"},
            #token{kind = comma},
            #token{kind = int, lexeme = ~"0"},
            #token{kind = newline},
            #token{kind = ident, lexeme = ~"nop"}
        ],
        lex(~"mov r16, 0\nnop")
    ).

read_ident_test() ->
    ?assertMatch({#token{kind = ident, lexeme = ~"foo"}, ~""}, read_ident(~"foo", <<>>, 1)).

read_int_test() ->
    ?assertMatch({#token{kind = int, lexeme = ~"123"}, ~"abc"}, read_int(~"123abc", <<>>, 1)).

tokenize_word_test() ->
    ?assertMatch(#token{kind = ident, lexeme = ~"foo123"}, tokenize_word(~"foo123", 1)).

-endif.
