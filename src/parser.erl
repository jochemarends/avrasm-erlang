-module(parser).
-moduledoc """
Parser for AVR asembly tokens, following common AVR assembly syntax
conventions.

The parser module follows the following grammar, expressed in EBNF notation:

    PROGRAM     = [LABEL], [INSTRUCTION], {NEWLINE, [LABEL], [INSTRUCTION]};
    LABEL       = IDENTIFIER, ":" ;
    INSTRUCTION = IDENTIFIER, [OPERANDS] ;
    OPERANDS    = OPERAND, {",", OPERAND} ;
    OPERAND     = INTEGER | IDENTIFIER ;
""".

-export([
    parse_tokens/1,
    parse/1,
    parse_label/1,
    parse_ix/1,
    parse_operands/1,
    parse_operand/1,
    format_error_kind/1
]).

-include("lexer.hrl").
-include("parser.hrl").

-doc """
Parses all tokens.

Returns the parsed constructs on success, or an error on failure
""".
-spec parse_tokens([token()]) -> {ok, [label() | ix()]} | {error, parse_error()}.
parse_tokens(Tokens) ->
    parse_tokens(Tokens, []).

-spec parse_tokens([token()], [label() | ix()]) -> {ok, [label() | ix()]} | {error, parse_error()}.
parse_tokens(Tokens, Acc) ->
    case parse(Tokens) of
        {ok, done, []} ->
            {ok, lists:reverse(Acc)};
        {ok, Item, Rest} ->
            parse_tokens(Rest, [Item | Acc]);
        {error, _} = Error ->
            Error
    end.

-doc """
Parses either a label or an instruction.

Returns the parsed construct and the remaining tokens on success, or an error
on failure.

If the input contains no tokens that form a label or instruction, but is still
valid (e.g. a newline), `{ok, done, []}` is returned.
""".
-spec parse([token()]) -> {ok, label() | ix(), Rest} | {ok, done, []} | {error, parse_error()} when
    Rest :: [token()].
parse([#token{kind = ident}, #token{kind = colon} | _] = Tokens) ->
    parse_label(Tokens);
parse([#token{kind = ident} | _] = Tokens) ->
    parse_ix(Tokens);
parse([#token{kind = newline} | Tokens]) ->
    parse(Tokens);
parse([#token{kind = Kind, line = Line} | _]) ->
    Error = #parse_error{
        kind = {expected, label_or_ix, Kind},
        line = Line
    },
    {error, Error};
parse([]) ->
    {ok, done, []}.

-doc """
Parses a label, which is an identifier followed by a colon.

Returns the parsed label and the remaining tokens on success, or an error on
failure.
""".
-spec parse_label([token()]) -> {ok, label(), Rest} | {error, parse_error()} when Rest :: [token()].
parse_label([#token{kind = ident, lexeme = Lexeme} = Token, #token{kind = colon} | Tokens]) when
    is_binary(Lexeme)
->
    Label = #label{name = Lexeme, line = Token#token.line},
    {ok, Label, Tokens}.

-doc """
Parses an instruction, which is an identifier followed by comma-seperated
operands.

The operands are parsed using `parse_operands/1`.

Returns the parsed instruction and the remaining tokens on success, or an error
on failure.
""".
-spec parse_ix([token()]) -> {ok, ix(), Rest} | {error, parse_error()} when Rest :: [token()].
parse_ix([#token{kind = ident, lexeme = Lexeme, line = Line} | Tokens]) when is_binary(Lexeme) ->
    case parse_operands(Tokens) of
        {ok, Operands, RemainingTokens} ->
            Ix = #ix{mnemonic = Lexeme, operands = Operands, line = Line},
            {ok, Ix, RemainingTokens};
        {error, _} = Err ->
            Err
    end.

-doc """
Parses comma-separated operands.

Each operand is parsed using `parse_operand/1`.

Returns the parsed operands on success, or an error on failure.
""".
-spec parse_operands([token()]) -> {ok, [operand()], Rest} | {error, parse_error()} when
    Rest :: [token()].
parse_operands([#token{kind = newline} | Tokens]) ->
    {ok, [], Tokens};
parse_operands([#token{line = Line} | _] = Tokens) ->
    case parse_operand(Tokens) of
        {ok, Operand, [#token{kind = comma} | Rest]} ->
            case parse_operands(Rest) of
                {ok, TrailingOperands, Rest1} ->
                    Operands = [Operand | TrailingOperands],
                    {ok, Operands, Rest1};
                {error, _} = Err ->
                    Err
            end;
        {ok, Operand, [#token{kind = newline} | _] = Rest} ->
            {ok, [Operand], Rest};
        {ok, Operand, [] = Rest} ->
            {ok, [Operand], Rest};
        {ok, _, [#token{kind = Kind} | _Rest]} ->
            {error, #parse_error{kind = {expected, comma, Kind}, line = Line}};
        {error, _} = Err ->
            Err
    end.

-doc """
Parses an operand, which is either an integer or an identifier.

Integer literals follow the lexical rules described in `m:lexer`.

Returns the parsed operand and the remaining tokens on success, or an error on
failure.
""".
-spec parse_operand([token()]) -> {ok, operand(), Rest} | {error, parse_error()} when
    Rest :: [token()].
parse_operand([#token{kind = int, lexeme = Lexeme} | Tokens]) when is_binary(Lexeme) ->
    case string:to_integer(binary_to_list(Lexeme)) of
        {Int, ""} -> {ok, {int, Int}, Tokens}
    end;
parse_operand([#token{kind = ident, lexeme = <<$r, Rest/binary>> = Lexeme} | Tokens]) ->
    case string:to_integer(binary_to_list(Rest)) of
        {Int, ""} when Int >= 0, Int =< 31 ->
            case Rest of
                ~"0" ->
                    {ok, {register, Int}, Tokens};
                <<"0", _/binary>> ->
                    {ok, {label, Lexeme}, Tokens};
                _ ->
                    {ok, {register, Int}, Tokens}
            end;
        _ ->
            {ok, {label, Lexeme}, Tokens}
    end;
parse_operand([#token{kind = ident, lexeme = Lexeme} | Tokens]) when is_binary(Lexeme) ->
    Label = {label, Lexeme},
    {ok, Label, Tokens};
parse_operand([#token{kind = Kind, line = Line}]) ->
    {error, #parse_error{kind = {expected, operand, Kind}, line = Line}}.

-doc """
Describes the kind of parse error.
""".
-spec format_error_kind(parse_error_kind()) -> io_lib:chars().
format_error_kind({expected, What, Found}) ->
    Expected =
        case What of
            label_or_ix -> "a label or instruction";
            comma -> lexer:format_token_kind(comma);
            operand -> "an operand"
        end,
    io_lib:format("expected ~ts, found ~ts", [Expected, lexer:format_token_kind(Found)]).

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

parse_label_test() ->
    Tokens = [#token{kind = ident, lexeme = ~"foo", line = 1}, #token{kind = colon, line = 1}],
    ?assertMatch({ok, #label{name = ~"foo", line = 1}, []}, parse_label(Tokens)).

parse_ix_test() ->
    Tokens = [#token{kind = ident, lexeme = ~"nop", line = 1}, #token{kind = newline, line = 1}],
    ?assertMatch({ok, #ix{mnemonic = ~"nop", operands = []}, []}, parse_ix(Tokens)).

parse_operands_test() ->
    ?assertMatch({ok, [], []}, parse_operands([#token{kind = newline, line = 1}])),
    ?assertMatch(
        {ok, [{register, 0}], [#token{kind = newline}]},
        parse_operands([
            #token{kind = ident, lexeme = ~"r0", line = 1}, #token{kind = newline, line = 1}
        ])
    ),
    ?assertMatch(
        {error, #parse_error{kind = {expected, comma, int}}},
        parse_operands([
            #token{kind = ident, lexeme = ~"r0", line = 1},
            #token{kind = int, lexeme = ~"8", line = 1}
        ])
    ),
    ?assertMatch(
        {ok, [{label, ~"foo"}, {int, 8}], []},
        parse_operands([
            #token{kind = ident, lexeme = ~"foo", line = 1},
            #token{kind = comma, line = 1},
            #token{kind = int, lexeme = ~"8", line = 1}
        ])
    ),
    ?assertMatch(
        {ok,
            [
                {label, ~"r00"},
                {register, 31},
                {label, ~"r32"}
            ],
            []},
        parse_operands([
            #token{kind = ident, lexeme = ~"r00", line = 1},
            #token{kind = comma, line = 1},
            #token{kind = ident, lexeme = ~"r31", line = 1},
            #token{kind = comma, line = 1},
            #token{kind = ident, lexeme = ~"r32", line = 1}
        ])
    ).

-endif.
