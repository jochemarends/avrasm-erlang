-module(parser).
-moduledoc """
Parser for AVR assembly.

Converts tokens into an Abstract Syntax Tree (AST), which for now is just a list of
instructions. 
""".

-export([parse_instruction/1]).

-doc """
Parses an instruction, which is an identifier followed by comma-seperated operands.

See `parse_operands/1` for how operands get parsed. 

Returns the parsed instruction and the remaining tokens as `{ok, Ix,
RemainingTokens}` on success, or an error as `{error, Reason}` on failure.
""".
parse_instruction([{ident, Mnemonic} | Tokens]) ->
    case parse_operands(Tokens) of
        {ok, Operands, RemainingTokens} ->
            Ix = {ix, Mnemonic, Operands},
            {ok, Ix, RemainingTokens};
        {error, _} = Err ->
            Err
    end.

-doc """
Parses comma separated operands and returns them with remaining tokens as `{ok,
Operands, RemainingTokens}`, or  an error as `{error, Reason}`.

See `parse_operand/1` for how an operand gets parsed. 
""".
parse_operands([newline | Tokens]) ->
    {ok, [], Tokens};
parse_operands(Tokens) ->
    case parse_operand(Tokens) of
        {ok, Operand, [comma | Rest]} ->
            case parse_operands(Rest) of
                {ok, TrailingOperands, Rest1} ->
                    Operands = [Operand | TrailingOperands],
                    {ok, Operands, Rest1};
                {error, _} = Err ->
                    Err
            end;
        {ok, Operand, [newline | Rest]} ->
            {ok, [Operand], Rest};
        {ok, _, _} ->
            {error, expected_comma};
        {error, _} = Err ->
            Err
    end.

-doc """
Parses an operand, which is either an integer literal or an identifier for now.

Returns the parsed operand and the remaining tokens as `{ok, Operand, RemainingTokens}` on success, or an error as `{error, Reason}` on failure.
""".
parse_operand([{int, _} = Operand | Tokens]) -> {ok, Operand, Tokens};
parse_operand([{ident, _} = Operand | Tokens]) -> {ok, Operand, Tokens};
parse_operand(_) -> {error, expected_operand}.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

parse_instruction_test() ->
    Tokens = [{ident, ~"nop"}, newline],
    ?assertEqual({ok, {ix, ~"nop", []}, []}, parse_instruction(Tokens)).

parse_operands_test() ->
    ?assertEqual({ok, [], []}, parse_operands([newline])),
    ?assertEqual({ok, [{ident, ~"r0"}], []}, parse_operands([{ident, ~"r0"}, newline])),
    ?assertEqual(
        {error, expected_comma},
        parse_operands([{ident, ~"r0"}, {int, ~"8"}, newline])
    ),
    ?assertEqual(
        {ok, [{ident, ~"r0"}, {int, ~"8"}], []},
        parse_operands([{ident, ~"r0"}, comma, {int, ~"8"}, newline])
    ).

-endif.
