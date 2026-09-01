-ifndef(ENCODER_HRL).
-define(ENCODER_HRL, true).

-record(encode_error, {
    kind :: encode_error_kind(),
    line :: pos_integer()
}).

-type operand_kind() :: register | int | label.

-type encode_error_kind() ::
    {unsupported_mnemonic, Mnemonic :: binary()}
    | {operand_count_mismatch, Expected :: non_neg_integer(), Received :: non_neg_integer()}
    | {operand_kind_mismatch, Expected :: operand_kind(), Received :: operand_kind()}
    | {register_out_of_range, Min :: non_neg_integer(), Max :: non_neg_integer(),
        Received :: non_neg_integer()}
    | {int_out_of_range, Width :: pos_integer(), Value :: non_neg_integer()}.

-type encode_error() :: #encode_error{}.

-type encode_spec() ::
    {register, Min :: non_neg_integer(), Max :: non_neg_integer()}
    | {int, Width :: pos_integer()}.

-endif.
