-ifndef(ENCODER_HRL).
-define(ENCODER_HRL, true).

-record(encode_error, {
    kind :: encode_error_kind(),
    line :: pos_integer()
}).

-type encode_error_kind() :: {unsupported_mnemonic, binary()}.

-type encode_error() :: #encode_error{}.

-endif.
