-ifndef(ENCODER_HRL).
-define(ENCODER_HRL, true).

-doc """
Describes the kind of an operand.
""".
-type operand_kind() :: register | int | label.

-doc """
Describes the kind and details of an encoding error.
""".
-type encode_error_kind() ::
    {unsupported_ix, Mnemonic :: binary()}
    | {unexpected_operand_count, Expected :: non_neg_integer(), Got :: non_neg_integer()}
    | {unexpected_operand_kind, Expected :: operand_kind(), Got :: operand_kind()}
    | {register_out_of_range, Min :: non_neg_integer(), Max :: non_neg_integer(),
        Got :: non_neg_integer()}
    | {int_out_of_range, Width :: pos_integer(), Value :: non_neg_integer()}.

-record(encode_error, {
    kind :: encode_error_kind(),
    line :: pos_integer()
}).

-doc """
Represents an encoding error containing its kind and line number.
""".
-type encode_error() :: #encode_error{}.

-doc """
Describes the constraints for an operand.
""".
-type encode_spec() ::
    {register, Min :: non_neg_integer(), Max :: non_neg_integer()}
    | {int, Width :: pos_integer()}.

-endif.
