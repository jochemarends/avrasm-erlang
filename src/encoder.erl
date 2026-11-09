-module(encoder).

-export([encode_ix/1, ix_size/1]).

-include("parser.hrl").
-include("encoder.hrl").

-moduledoc """
Encoder for AVR assembly.

The encoder turns an Abstract Syntax Tree (AST) into machine code.
""".

-doc """
Encodes an instruction to it's machine code representation.

Returns `{ok, Binary}` on success, or an error as `{error, Reason}` on failure.
""".
-spec encode_ix(ix()) -> {ok, binary()} | {error, encode_error()}.
encode_ix(#ix{mnemonic = Mnemonic} = Ix) ->
    Operands = Ix#ix.operands,
    case validate_ix(Ix) of
        ok ->
            case Mnemonic of
                ~"nop" ->
                    {ok, <<0:16>>};
                ~"adc" ->
                    % syntax: adc Rd, Rr
                    % opcode: 000111rdddddrrrr
                    [{register, Rd}, {register, Rr}] = Operands,
                    <<A:1/bitstring, C:4/bitstring>> = <<Rr:5>>,
                    B = <<Rd:5>>,
                    {ok, <<2#000111:6, A/bitstring, B/bitstring, C/bitstring>>};
                ~"add" ->
                    % syntax: add, Rd, Rr
                    % opcode: 0000 11rd dddd rrrr
                    [{register, Rd}, {register, Rr}] = Operands,
                    <<A:1/bitstring, C:4/bitstring>> = <<Rr:5>>,
                    B = <<Rd:5>>,
                    {ok, <<2#000011:6, A/bitstring, B/bitstring, C/bitstring>>};
                ~"jmp" ->
                    % syntax: jmp k
                    % opcode: 1001 010k kkkk 110k
                    %         kkkk kkkk kkkk kkkk
                    [{int, K}] = Operands,
                    <<A:5/bitstring, B:17/bitstring>> = <<K:22>>,
                    {ok, <<2#1001010:7, A/bitstring, 2#110:3, B/bitstring>>};
                ~"out" ->
                    % syntax: out k, r
                    % opcode: 1011 1kkr rrrr kkkk
                    [{int, K}, {register, R}] = Operands,
                    <<A:2/bitstring, C:4/bitstring>> = <<K:6>>,
                    <<B:5/bitstring>> = <<R:5>>,
                    {ok, <<2#10111:5, A/bitstring, B/bitstring, C/bitstring>>};
                ~"ldi" ->
                    % syntax: ldi d, k
                    % opcode: 1110 kkkk dddd kkkk
                    [{register, D}, {int, K}] = Operands,
                    <<A:4/bitstring, C:4/bitstring>> = <<K:8>>,
                    B = <<(D - 16):4>>,
                    {ok, <<2#1110:4, A/bitstring, B/bitstring, C/bitstring>>}
            end;
        {error, _} = Err ->
            Err
    end.

-doc """
Obtain the arguments constraints of an instruction given its mnemonic.
""".
-spec ix_spec(binary()) -> [encode_spec()] | error.
ix_spec(~"nop") -> [];
ix_spec(~"adc") -> [{register, 0, 31}, {register, 0, 31}];
ix_spec(~"add") -> [{register, 0, 31}, {register, 0, 31}];
ix_spec(~"jmp") -> [{int, 22}];
ix_spec(~"out") -> [{int, 6}, {register, 0, 31}];
ix_spec(~"ldi") -> [{register, 16, 31}, {int, 8}];
ix_spec(_) -> error.

-doc """
Obtain the number of words the machine code of instruction is wide.
""".
-spec ix_size(binary()) -> pos_integer() | error.
ix_size(~"nop") -> 1;
ix_size(~"adc") -> 1;
ix_size(~"add") -> 1;
ix_size(~"jmp") -> 2;
ix_size(~"out") -> 1;
ix_size(~"ldi") -> 1;
ix_size(_) -> error.

-spec validate_ix(ix()) -> ok | {error, encode_error()}.
validate_ix(Ix) ->
    case ix_spec(Ix#ix.mnemonic) of
        error ->
            {error, #encode_error{kind = {unsupported_mnemonic, Ix#ix.mnemonic}, line = Ix#ix.line}};
        Spec ->
            case length(Spec) =:= length(Ix#ix.operands) of
                false ->
                    {error, #encode_error{
                        kind = {operand_count_mismatch, length(Spec), length(Ix#ix.operands)},
                        line = Ix#ix.line
                    }};
                true ->
                    validate_operands(Spec, Ix#ix.operands, Ix#ix.line)
            end
    end.

-doc """
Extracts the operand kind  from an operand.
""".
-spec operand_kind(operand()) -> operand_kind().
operand_kind({register, _}) -> register;
operand_kind({label, _}) -> label;
operand_kind({int, _}) -> int.

-doc """
Extracts the expected operand kind from a spec.
""".
-spec expected_operand_kind(encode_spec()) -> operand_kind().
expected_operand_kind({register, _, _}) -> register;
expected_operand_kind({int, _}) -> int.

-doc """
Checks whether operands conforms to constraints.
""".
-spec validate_operands([encode_spec()], [operand()], pos_integer()) ->
    ok | {error, encode_error()}.
validate_operands([], [], _) ->
    ok;
validate_operands([Spec | RemainingSpec], [Operand | RemainingOperands], Line) ->
    case validate_operand(Spec, Operand, Line) of
        ok ->
            validate_operands(RemainingSpec, RemainingOperands, Line);
        Error ->
            Error
    end.

-spec validate_operand(encode_spec(), operand(), pos_integer()) -> ok | {error, encode_error()}.
validate_operand(Spec, Operand, Line) ->
    case {Spec, Operand} of
        {{register, Min, Max}, {register, Received}} ->
            if
                Received >= Min, Received =< Max ->
                    ok;
                true ->
                    Error = #encode_error{
                        kind = {register_out_of_range, Min, Max, Received}, line = Line
                    },
                    {error, Error}
            end;
        {{int, Width}, {int, Received}} ->
            if
                Received >= 0, Received < (1 bsl Width) ->
                    ok;
                true ->
                    Error = #encode_error{
                        kind = {int_out_of_range, Width, Received}, line = Line
                    },
                    {error, Error}
            end;
        _ ->
            Error = #encode_error{
                kind = {operand_kind_mismatch, expected_operand_kind(Spec), operand_kind(Operand)},
                line = Line
            },
            {error, Error}
    end.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

encode_ix_test() ->
    ?assertEqual({ok, <<0:16>>}, encode_ix(#ix{mnemonic = ~"nop", operands = [], line = 1})),
    ?assertEqual(
        {ok, <<2#0000110000000000:16>>},
        encode_ix(#ix{mnemonic = ~"add", operands = [{register, 0}, {register, 0}], line = 1})
    ),
    ?assertMatch(
        {error, #encode_error{kind = {unsupported_mnemonic, ~"foo"}}},
        encode_ix(#ix{mnemonic = ~"foo", operands = [{register, 0}, {register, 0}], line = 1})
    ),
    ?assertMatch(
        {error, #encode_error{kind = {operand_count_mismatch, 2, 3}}},
        encode_ix(#ix{
            mnemonic = ~"adc", operands = [{register, 0}, {register, 0}, {register, 0}], line = 1
        })
    ),
    ?assertMatch(
        {error, #encode_error{kind = {operand_kind_mismatch, register, int}}},
        encode_ix(#ix{mnemonic = ~"adc", operands = [{register, 0}, {int, 3}], line = 1})
    ).

-endif.
