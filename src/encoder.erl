-module(encoder).

-export([encode_ix/1]).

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
encode_ix(#ix{mnemonic = Mnemonic, line = Line}) ->
    case Mnemonic of
        ~"nop" -> {ok, <<0:16>>};
        _ -> {error, #encode_error{kind = {unsupported_mnemonic, Mnemonic}, line = Line}}
    end.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

encode_ix_test() ->
    ?assertEqual({ok, <<0:16>>}, encode_ix(#ix{mnemonic = ~"nop", operands = [], line = 1})).

-endif.
