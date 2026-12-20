-ifndef(PARSER_HRL).
-define(PARSER_HRL, true).

-include("lexer.hrl").

-doc """
Describes the kind and details of an operand.
""".
-type operand() :: {register, non_neg_integer()} | {label, binary()} | {int, integer()}.

-record(ix, {
    mnemonic :: binary(),
    operands :: [operand()],
    line :: pos_integer()
}).

-doc """
Represents an instruction containing its mnemonic, operands and line number.
""".
-type ix() :: #ix{}.

-record(label, {
    name :: binary(),
    line :: pos_integer()
}).

-doc """
Represents a label containing its identifier and line number.
""".
-type label() :: #label{}.

-doc """
Describes the kind and details of a parse error.
""".
-type parse_error_kind() ::
    {expected, label_or_ix, Got :: token_kind()}
    | {expected, comma, Got :: token_kind()}
    | {expected, operand, Got :: token_kind()}.

-record(parse_error, {
    kind :: parse_error_kind(),
    %% There's not always token to take the position from.
    line :: pos_integer() | undefined
}).

-doc """
Represents a parse error containing its kind and line number.
""".
-type parse_error() :: #parse_error{}.

-endif.
