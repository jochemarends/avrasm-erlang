-module(encoder).

-export([
    ixs/0,
    encode_ixs/2,
    encode_ix/1,
    validate_ix/1,
    validate_operands/3,
    validate_operand/3,
    format_error_kind/1
]).

-include("parser.hrl").
-include("encoder.hrl").

-moduledoc """
Encoder for AVR assembly instructions.
""".

-doc """
Provides an operand contraints and encoding size in words given for
each mnemonic.
""".
ixs() ->
    #{
        ~"nop" => #{
            spec => [],
            size => 1
        },
        ~"adc" => #{
            spec => [{register, 0, 31}, {register, 0, 31}],
            size => 1
        },
        ~"add" => #{
            spec => [{register, 0, 31}, {register, 0, 31}],
            size => 1
        },
        ~"jmp" => #{
            spec => [{int, 22}],
            size => 2
        },
        ~"out" => #{
            spec => [{int, 6}, {register, 0, 31}],
            size => 1
        },
        ~"ldi" => #{
            spec => [{register, 16, 31}, {int, 8}],
            size => 1
        }
    }.

-doc """
Encodes all instructions of a parsed program.

The encoder expect all symbols to be already resolved. Labels declarations are
ignored and unresolved symbdols result in an error.

The second argmunts specifies the byte order (big-endian or little-endian) used
when encoding each word of an instruction.
""".
-spec encode_ixs([ix() | label()], little | big) -> {ok, binary()} | {error, encode_error()}.
encode_ixs(Items, Endianess) ->
    encode_ixs(Items, Endianess, <<>>).

-spec encode_ixs([ix() | label()], little | big, binary()) ->
    {ok, binary()} | {error, encode_error()}.
encode_ixs([], _, Acc) ->
    {ok, Acc};
encode_ixs([#ix{} = Ix | Rest], Endianess, Acc) ->
    maybe
        {ok, Encoded0} ?= encode_ix(Ix),
        Encoded1 =
            case Endianess of
                little ->
                    (<<<<W:16/little>> || <<W:16>> <= Encoded0>>);
                big ->
                    Encoded0
            end,
        encode_ixs(Rest, Endianess, <<Acc/binary, Encoded1/binary>>)
    end;
encode_ixs([_Item | Rest], Endianess, Acc) ->
    encode_ixs(Rest, Endianess, Acc).

-doc """
Encodes an instruction to it's machine code representation.

Returns the encoded instructions as `binary` using big-endian byte order on
success, or an error on failure.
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
                    % syntax: add Rd, Rr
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
Checks whether an instruction contains valid combination of mnemonic and
operands.
""".
-spec validate_ix(ix()) -> ok | {error, encode_error()}.
validate_ix(#ix{mnemonic = Mnemonic, operands = Operands, line = Line}) ->
    case maps:find(Mnemonic, ixs()) of
        error ->
            Error = #encode_error{
                kind = {unsupported_ix, Mnemonic},
                line = Line
            },
            {error, Error};
        {ok, #{spec := Spec}} ->
            if
                length(Spec) =:= length(Operands) ->
                    validate_operands(Spec, Operands, Line);
                true ->
                    Error = #encode_error{
                        kind = {unexpected_operand_count, length(Spec), length(Operands)},
                        line = Line
                    },
                    {error, Error}
            end
    end.

-doc """
Checks whether operands conform to constraints.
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

-doc """
Checks whether an operand conforms to an constraints.
""".
-spec validate_operand(encode_spec(), operand(), pos_integer()) -> ok | {error, encode_error()}.
validate_operand(Spec, Operand, Line) ->
    case {Spec, Operand} of
        {{register, Min, Max}, {register, Received}} ->
            if
                Received >= Min, Received =< Max ->
                    ok;
                true ->
                    Error = #encode_error{
                        kind = {register_out_of_range, Min, Max, Received},
                        line = Line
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
            ExpectedKind = element(1, Spec),
            ReceivedKind = element(1, Operand),
            Error = #encode_error{
                kind = {unexpected_operand_kind, ExpectedKind, ReceivedKind},
                line = Line
            },
            {error, Error}
    end.

-doc """
Describes the kind of encode error.
""".
-spec format_error_kind(encode_error_kind()) -> io_lib:chars().
format_error_kind({unsupported_ix, Mnemonic}) ->
    io_lib:format("unsupported instruction '~ts'", [Mnemonic]);
format_error_kind({unexpected_operand_count, Expected, Found}) ->
    io_lib:format("expected ~B operands, found ~B", [Expected, Found]);
format_error_kind({int_out_of_range, Width, Value}) ->
    io_lib:format("expected an ~B-bit value, found ~B", [Width, Value]).

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

encode_ix_test() ->
    ?assertEqual({ok, <<0:16>>}, encode_ix(#ix{mnemonic = ~"nop", operands = [], line = 1})),
    ?assertEqual(
        {ok, <<2#0000110000000000:16>>},
        encode_ix(#ix{mnemonic = ~"add", operands = [{register, 0}, {register, 0}], line = 1})
    ),
    ?assertMatch(
        {error, #encode_error{kind = {unsupported_ix, ~"foo"}}},
        encode_ix(#ix{mnemonic = ~"foo", operands = [{register, 0}, {register, 0}], line = 1})
    ),
    ?assertMatch(
        {error, #encode_error{kind = {unexpected_operand_count, 2, 3}}},
        encode_ix(#ix{
            mnemonic = ~"adc",
            operands = [{register, 0}, {register, 0}, {register, 0}],
            line = 1
        })
    ),
    ?assertMatch(
        {error, #encode_error{kind = {unexpected_operand_kind, register, int}}},
        encode_ix(#ix{mnemonic = ~"adc", operands = [{register, 0}, {int, 3}], line = 1})
    ).

-endif.
