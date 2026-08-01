-module(encoder).

-export([encode_ix/1]).

-moduledoc """
Encoder for AVR assembly.   

The encoder turns an Abstract Syntax Tree (AST) into machine code.
""".

-doc """
Encodes an instruction to it's machine code representation.

Returns `{ok, Binary}` on success, or an error as `{error, Reason}` on failure.
""".
encode_ix({ix, Mnemonic, _Operands}) ->
    case Mnemonic of
        ~"nop" -> {ok, <<0:16>>};
        _ -> {error, unsupported_mnemonic}
    end.

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

encode_ix_test() ->
    ?assertEqual({ok, <<0:16>>}, encode_ix({ix, ~"nop", []})).

-endif.
