-module(ihex).
-export([
    write/3,
    checksum/1
]).

-moduledoc """
Encoding binaries using the Intel HEX format.
""".

-doc """
Encodes a binary as one or more record. 

In the Intel HEX format, a record is a sequence of bytes that is associated
with an offset. A record can encode no more than 256 bytes of data. When a
binary larger than 256-bytes is given as input, the result will contain
multiple records, split by a newline character.

Each record has a type, which can be an integer value from `0` till `5`. `data`
and `eof` can be passed instead of `0` and `1` respectively.
""".
-spec write(Offset, RecordType, binary()) -> binary() when
    RecordType :: 0..5 | data | eof, Offset :: non_neg_integer().
write(Offset, data, Bytes) ->
    write(Offset, 16#00, Bytes);
write(Offset, eof, Bytes) ->
    write(Offset, 16#01, Bytes);
write(Offset, Type, <<A:16#ff/binary-unit:8, B/binary>> = Bytes) when byte_size(Bytes) > 16#ff ->
    <<(write(Offset, Type, A))/binary, $\n, (write(Offset + 16#ff, Type, B))/binary>>;
write(Offset, Type, Bytes) ->
    Record = <<(byte_size(Bytes)):8, Offset:16, Type:8, Bytes/binary>>,
    Checksum = checksum(Record),
    Encoded = <<
        <<(io_lib:bformat("~2.16.0B", [B]))/binary>>
     || <<B:8>> <= <<Record/binary, Checksum:8>>
    >>,
    <<$:, Encoded/binary>>.

-doc """
Computes a checksum for a binary, which can be used to verify encoded data has
not been corrupted.

In the Intel HEX format, for a sequence of bytes, its checksum is computed by
first summing the bytes up, and then taking the two's complement of the least
significant byte of that summation.
""".
-spec checksum(binary()) -> byte().
checksum(Bin) ->
    Bytes = binary:bin_to_list(Bin),
    binary:last(<<(-binary:last(<<(lists:sum(Bytes))>>))>>).

-ifdef(TEST).
-include_lib("eunit/include/eunit.hrl").

checksum_test() ->
    Received = checksum(<<16#03, 16#00, 16#30, 16#00, 16#02, 16#33, 16#7A>>),
    Expected = 16#1E,
    ?assertEqual(Expected, Received).

hello_world_test() ->
    Received = ihex:write(0, 0, ~"hello world"),
    Expected = ~":0B00000068656C6C6F20776F726C6499",
    ?assertEqual(Expected, Received).

-endif.
