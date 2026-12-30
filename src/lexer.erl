-module(lexer).
-moduledoc """
Lexer for AVR assembly source code, following common AVR assembly syntax
conventions.

Whitespace is ignored, except for newlines, which are important for parsing.

Identifiers start with an alphabetic character or underscore, followed by zero
or more alphanumeric characters or underscores.

Directives start with a period (.).

Integers consist of one or more decimal digits (`0` through `9`), without a
sign or separator.
""".

-export([
    lex/1,
    tokenize/2,
    scan_ident/1,
    scan_ident_tail/2,
    scan_digits/2,
    read_directive/2,
    format_error_kind/1,
    format_token_kind/1
]).

-include("lexer.hrl").

-define(IS_LETTER(C), (C >= $a andalso C =< $z orelse C >= $A andalso C =< $Z)).

-define(IS_DIGIT(C), (C >= $0 andalso C =< $9)).

-define(IS_WHITESPACE(C), (C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r)).

-doc """
Performs lexical tokenization on a binary.

Returns a list of tokens on success, or the first encountered error.
""".
-spec lex(binary()) -> {ok, [token()]} | {error, lex_error()}.
lex(Input) -> lex(Input, [], 1).

-spec lex(binary(), [token()], pos_integer()) -> {ok, [token()]} | {error, lex_error()}.
lex(<<>>, Tokens, _Line) ->
    {ok, lists:reverse(Tokens)};
lex(Input, Tokens, Line0) ->
    maybe
        {ok, Token, Rest} ?= tokenize(Input, Line0),
        Line1 = case Token#token.kind of
            newline -> Line0 + 1;
            _ -> Line0
        end,
        lex(Rest, [Token | Tokens], Line1)
    end.

-doc """
Reads the next lexical token from a binary.

Returns the token and the remaining binary on success, or an error on failure.
""".
-spec tokenize(binary(), pos_integer()) -> {ok, token(), Rest :: binary()} | {error, lex_error()}.
tokenize(<<C, Rest0/binary>>, Line) when ?IS_LETTER(C); C =:= <<$_>> ->
    {Ident, Rest1} = scan_ident_tail(Rest0, <<C>>),
    Token = #token{kind = ident, lexeme = Ident, line = Line},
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
Reads a leading identifier from a binary.

Identifiers start with an alphabetic character or underscore, followed by zero
or more alphanumeric characters or underscores.

Returns the read identifier as a binary on success, or `error` if the first
character is neither alphabetic nor an underscore.
""".
-spec scan_ident(binary()) -> {ok, Ident :: binary(), Rest :: binary()} | error.
scan_ident(<<C, Rest0/binary>>) when ?IS_LETTER(C); C =:= $_ ->
    {Ident, Rest1} = scan_ident_tail(Rest0, <<C>>),
    {ok, Ident, Rest1};
scan_ident(_) ->
    error.

-doc """
Appends leading alphanumeric characters or underscores to an accumulator.

In contrast to `scan_ident/1`, this function never returns an error because the
accumulator is expected to already contain a valid identifier and the tail can
be empty.

Returns the updated accumulator and the remaining binary.
""".
-spec scan_ident_tail(binary(), nonempty_binary()) -> {Ident :: binary(), Rest :: binary()}.
scan_ident_tail(<<C, Rest/binary>>, Acc) when ?IS_LETTER(C); ?IS_DIGIT(C); C =:= $_ ->
    scan_ident_tail(Rest, <<Acc/binary, C>>);
scan_ident_tail(Rest, Acc) ->
    {Acc, Rest}.

-doc """
Appends leading digits (`0` through `9`) to an accumulator.

Returns the updated accumulator and the remaining binary.
""".
-spec scan_digits(binary(), binary()) -> {Digits :: binary(), Rest :: binary()}.
scan_digits(<<C, Rest/binary>>, Acc) when ?IS_DIGIT(C) ->
    scan_digits(Rest, <<Acc/binary, C>>);
scan_digits(Rest, Acc) ->
    {Acc, Rest}.

-doc """
Reads a leading identifier from a binary and interprets it as a directive.

The directive is read following the same rules as `scan_ident/1`.
The '.' character introducing the directive must not have been consumed yet.

Returns the directive as a token on success, or an error on failure.
""".
-spec read_directive(nonempty_binary(), pos_integer()) ->
    {ok, token(), Rest :: binary()} | {error, lex_error()}.
read_directive(<<$., AfterDot/binary>>, Line) ->
    case scan_ident(AfterDot) of
        {ok, Ident, Rest} ->
            Directive =
                case Ident of
                    ~"dw" ->
                        {ok, word};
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

-doc """
Describes the kind of lexical error.
""".
-spec format_error_kind(lex_error_kind()) -> io_lib:chars().
format_error_kind({illegal_char, Found}) ->
    io_lib:format("illegal character '~c'", [Found]);
format_error_kind({unknown_directive, Found}) ->
    io_lib:format("unknown directive '~s'", [Found]);
format_error_kind({expected, directive, Found}) ->
    io_lib:format("expected a directive, found '~s'", [Found]);
format_error_kind({expected, ident, Found}) ->
    io_lib:format("expected an identifier, found '~s'", [Found]).

-doc """
Describes a token.
""".
-spec format_token_kind(token_kind()) -> io_lib:chars().
format_token_kind(comma) -> "','";
format_token_kind(colon) -> "':'";
format_token_kind(newline) -> "end of line";
format_token_kind(ident) -> "an identifier";
format_token_kind(int) -> "an integer";
format_token_kind({directive, word}) -> ".dw".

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
