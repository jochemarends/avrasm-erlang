-module(lexer).
-moduledoc """
Lexer for AVR assembly source code.

A lexer breaks up the source code into small units called tokens. The lexer
supports identifiers, integer literals, and the comma operator. Whitespace is
ignored except for newline characters.
""".

-export([lex/1]).

-include("lexer.hrl").

-define(IS_LETTER(C), (C >= $a andalso C =< $z orelse C >= $A andalso C =< $Z)).

-define(IS_DIGIT(C), (C >= $0 andalso C =< $9)).

-define(IS_WHITESPACE(C), (C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r)).

-doc """
Turns a binary into a list of tokens.
""".
-spec lex(binary()) -> {ok, [token()]} | {error, lex_error()}.
lex(Input) -> lex(Input, [], 1).

-spec lex(binary(), [token()], pos_integer()) -> {ok, [token()]} | {error, lex_error()}.
lex(<<>>, Tokens, _Line) ->
    {ok, lists:reverse(Tokens)};
lex(Input, Tokens, Line) ->
    maybe
        {ok, Token, Rest} ?= tokenize(Input, Line),
        lex(Rest, [Token | Tokens], Line)
    end.

-spec tokenize(binary(), pos_integer()) -> {ok, token(), Rest :: binary()} | {error, lex_error()}.
tokenize(<<C, Rest0/binary>>, Line) when ?IS_LETTER(C); C =:= <<$_>> ->
    {Token, Rest1} = read_ident(Rest0, <<C>>, Line),
    {ok, Token, Rest1};
tokenize(<<C, Rest0/binary>>, Line) when ?IS_DIGIT(C) ->
    {Digits, Rest1} = scan_digits(Rest0, <<C>>),
    Token = #token{kind = int, lexeme = Digits, line = Line},
    {ok, Token, Rest1};
tokenize(<<$,, Rest/binary>>, Line) ->
    {ok, #token{kind = comma, line = Line}, Rest};
tokenize(<<$:, Rest/binary>>, Line) ->
    {ok, #token{kind = colon, line = Line}, Rest};
tokenize(<<$\n, Rest/binary>>, Line) ->
    {ok, #token{kind = newline, line = Line}, Rest};
tokenize(<<$., _/binary>> = Bin, Line) ->
    read_directive(Bin, Line);
tokenize(<<C, Rest/binary>>, Line) when ?IS_WHITESPACE(C) ->
    tokenize(Rest, Line);
tokenize(<<C, _/binary>>, Line) ->
    {error, #lex_error{kind = {illegal_char, <<C>>}, line = Line}}.

-doc """
Reads a leading identifier, which is an alphabetic character or underscore,
followed by any number of alpanumeric characters or underscores.

Returns the identifier as `{ok, Ident, Rest}` on success, or `error` when the
first character is not alphabetic or an underscore.
""".
-spec scan_ident(binary()) -> {ok, Ident :: binary(), Rest :: binary()} | error.
scan_ident(<<C, Rest0/binary>>) when ?IS_LETTER(C); C =:= $_ ->
    {Ident, Rest1} = scan_ident_tail(Rest0, <<C>>),
    {ok, Ident, Rest1};
scan_ident(_)  ->
    error.

-doc """
Appends leading alphanumeric characters or underscores to an accumulator.

In contrast to `scan_ident/1`, this function never returns an error. Ensuring
the identifier has a valid start is the caller's responsibility, and an empty
tail is valid after all.
""".
-spec scan_ident_tail(binary(), nonempty_binary()) -> {Ident :: binary(), Rest :: binary()}.
scan_ident_tail(<<C, Rest/binary>>, Acc) when ?IS_LETTER(C); ?IS_DIGIT(C); C =:= $_ ->
    scan_ident_tail(Rest, <<Acc/binary, C>>);
scan_ident_tail(Rest, Acc) ->
    {Acc, Rest}.

-doc """
Appends leading digits, using Western Arabic numerals (0-9), to an accumulator.
""".
-spec scan_digits(binary(), binary()) -> {Digits :: binary(), Rest :: binary()}.
scan_digits(<<C, Rest/binary>>, Acc) when ?IS_DIGIT(C) ->
    scan_digits(Rest, <<Acc/binary, C>>);
scan_digits(Rest, Acc) ->
    {Acc, Rest}.

-doc """
Returns leading letters and digits as an identifier or keyword token, plus the
remaining input.
""".
-spec read_ident(binary(), nonempty_binary(), pos_integer()) -> {token(), Rest :: binary()}.
read_ident(Bin, Acc, Line) ->
    {Ident, Rest} = scan_ident_tail(Bin, Acc),
    Token = #token{kind = ident, lexeme = Ident, line = Line},
    {Token, Rest}.

-doc """
Parses the leading characters as an identifier, following the same rules as
`scan_ident/1`). If the identifier corresponds to a directive, returns a
directive token as `{ok, Token, RemainingTokens}`; otherwise, returns an error
as `{error, Reason, RemainingTokens}`.

The '.' character introducing the directive must not have been consumed yet.
""".
-spec read_directive(nonempty_binary(), pos_integer()) -> {ok, token(), Rest :: binary()} | {error, lex_error()}.
read_directive(<<$., AfterDot/binary>>, Line) ->
    case scan_ident(AfterDot) of
        {ok, Ident, Rest} ->
            Directive = case Ident of
                ~"dw" -> {ok, word};
                _ ->
                    Found = <<$., Ident/binary>>,
                    {error, #lex_error{kind = {unknown_directive, Found}, line = Line}}
            end,

            maybe
                {ok, D} ?= Directive,
                Lexeme = <<$., Ident/binary>>,
                Token = #token{kind = {directive, D}, lexeme = Lexeme, line = Line},
                {ok, Token, Rest}
            end;
        error ->
            % An identifier can only fail to scan if there is no valid leading character.
            Found = <<(binary:first(AfterDot))>>,
            Error = #lex_error{kind = {expected, ident, Found}, line = Line},
            {error, Error}
    end.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

lex_test() ->
    ?assertMatch(
        {ok, [
            #token{kind = int, lexeme = ~"1"},
            #token{kind = comma},
            #token{kind = ident, lexeme = ~"foo"}
        ]},
        lex(~"1, foo")
    ),

    ?assertMatch(
        {error, #lex_error{kind = {illegal_char, ~"~"}}},
        lex(~"~")
    ).

read_ident_test() ->
    ?assertMatch(
        {#token{kind = ident, lexeme = ~"foo"}, ~""},
        read_ident(~"foo", <<>>, 1)
    ).

read_directive_test() ->
    ?assertMatch(
        {error, #lex_error{kind = {unknown_directive, ~".foo"}}},
        read_directive(~".foo", 1)
    ),

    ?assertMatch(
        {ok, #token{kind = {directive, word}, lexeme = ~".dw"}, ~""},
        read_directive(~".dw", 1)
    ).

-endif.
