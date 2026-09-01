-module(parser).
-moduledoc """
Parser for AVR assembly.

Converts tokens into an Abstract Syntax Tree (AST), which for now is just a list of
instructions. 
""".

-export([parse_ix/1]).

-include("lexer.hrl").
-include("parser.hrl").

-doc """
Parses an instruction, which is an identifier followed by comma-seperated operands.

See `parse_operands/1` for how operands get parsed. 

Returns the parsed instruction and the remaining tokens as `{ok, Ix,
RemainingTokens}` on success, or an error as `{error, Reason}` on failure.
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
Parses comma separated operands and returns them with remaining tokens as `{ok,
Operands, RemainingTokens}`, or  an error as `{error, Reason}`.

See `parse_operand/1` for how an operand gets parsed. 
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
        {ok, Operand, [#token{kind = newline} | Rest]} ->
            {ok, [Operand], Rest};
        {ok, _, [#token{kind = Kind} | _Rest]} ->
            {error, #parse_error{kind = {expected, [comma], Kind}, line = Line}};
        {error, _} = Err ->
            Err
    end.

-doc """
Parses an operand, which is either an integer literal or an identifier for now.

Returns the parsed operand and the remaining tokens as `{ok, Operand, RemainingTokens}` on success, or an error as `{error, Reason}` on failure.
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
    {error, #parse_error{kind = {expected, [int, ident], Kind}, line = Line}}.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

parse_instruction_test() ->
    Tokens = [#token{kind = ident, lexeme = ~"nop", line = 1}, #token{kind = newline, line = 1}],
    ?assertMatch({ok, #ix{mnemonic = ~"nop", operands = []}, []}, parse_ix(Tokens)).

parse_operands_test() ->
    ?assertMatch({ok, [], []}, parse_operands([#token{kind = newline, line = 1}])),
    ?assertMatch(
        {ok, [{register, 0}], []},
        parse_operands([
            #token{kind = ident, lexeme = ~"r0", line = 1}, #token{kind = newline, line = 1}
        ])
    ),
    ?assertMatch(
        {error, #parse_error{kind = {expected, [comma], int}}},
        parse_operands([
            #token{kind = ident, lexeme = ~"r0", line = 1},
            #token{kind = int, lexeme = ~"8", line = 1},
            #token{kind = newline, line = 1}
        ])
    ),
    ?assertMatch(
        {ok, [{label, ~"foo"}, {int, 8}], []},
        parse_operands([
            #token{kind = ident, lexeme = ~"foo", line = 1},
            #token{kind = comma, line = 1},
            #token{kind = int, lexeme = ~"8", line = 1},
            #token{kind = newline, line = 1}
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
            #token{kind = ident, lexeme = ~"r32", line = 1},
            #token{kind = newline, line = 1}
        ])
    ).

-endif.
